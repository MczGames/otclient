Updater = {}

Updater.maxRetries = 5

local updaterWindow
local loadModulesFunction
local scheduledEvent
local httpOperationId = 0
local changeUrlDialog
local updaterPaused = false
local updaterProgress = 0
local resumeUpdaterProgress

local function onLog(level, message, time)
  if level == LogError then
    Updater.error(message)
    g_logger.setOnLog(nil)
  end
end

local function loadModules()
  if loadModulesFunction then
    local tmpLoadFunc = loadModulesFunction
    loadModulesFunction = nil
    tmpLoadFunc()
  end
end

-- Fusion Legacy: no celular o servidor de atualizacoes e estatico (scripts/publicar-patch.ps1, docs/apk-android.md).
local TEMPO_MANIFESTO = 4
local TEMPO_ARQUIVO = 30

local function comTempo(segundos, funcao)
  local antes = HTTP.timeout
  HTTP.timeout = segundos
  local operacao = funcao()
  HTTP.timeout = antes
  return operacao
end

local function semZeros(crc)
  return (tostring(crc or ''):lower():gsub('^0+', ''))
end

local function nativoLocal()
  local ok, dados = pcall(function() return json.decode(g_resources.readFileContents('/servidor.json')) end)
  return ok and type(dados) == 'table' and dados.nativo or nil
end

local function nomeNaUrl(arquivo)
  return (arquivo:gsub('[^%w%-%._~/]', function(c) return string.format('%%%02X', c:byte()) end))
end

local function downloadFiles(url, files, index, retries, doneCallback)
  if not updaterWindow then return end
  local entry = files[index]
  if not entry then -- finished
    return doneCallback()
  end
  local file = entry[1]
  local file_checksum = entry[2]

  if retries > 0 then
    updaterWindow.downloadStatus:setText(tr("Downloading (%i retry):\n%s", retries, file))
  else
    updaterWindow.downloadStatus:setText(tr("Downloading:\n%s", file))
  end
  updaterWindow.downloadProgress:setPercent(0)
  updaterWindow.mainProgress:setPercent(math.floor(100 * index / #files))

  -- Join the download base URL and the manifest path without altering the API endpoint.
  local baseUrl = url:gsub("/+$", "")
  local caminho = file:gsub("^/+", "")
  httpOperationId = comTempo(TEMPO_ARQUIVO, function() return HTTP.download(baseUrl .. "/" .. nomeNaUrl(caminho), file,
    function(file, checksum, err)
      if not err and semZeros(checksum) ~= semZeros(file_checksum) then
        err = "Invalid checksum of: " .. file .. ".\nShould be " .. file_checksum .. ", is: " .. checksum
      end
      if err then
        if retries >= Updater.maxRetries then
          Updater.error("Can't download file: " .. file .. ".\nError: " .. err)
        else
          scheduledEvent = scheduleEvent(function()
            downloadFiles(url, files, index, retries + 1, doneCallback)
          end, 250)
        end
        return
      end
      downloadFiles(url, files, index + 1, 0, doneCallback)
    end,
    function(progress, speed)
      updaterWindow.downloadProgress:setPercent(progress)
      updaterWindow.downloadProgress:setText(speed .. " kbps")
    end) end)
end

local function updateFiles(data, keepCurrentFiles)
  if not updaterWindow then return end

  if type(data) ~= "table" then
    return Updater.error("Invalid data from updater api (not table)")
  end

  if type(data.error) == 'string' and data.error:len() > 0 then
    return Updater.error(data.error)
  end

  if type(data.files) ~= 'table' or type(data.url) ~= 'string' or data.url:len() < 4 then
    return Updater.error("Invalid data from updater api: " .. json.encode(data, 2))
  end

  if data.keepFiles then
    keepCurrentFiles = true
  end

  -- Scan only the manifest files. A directory scope reads its whole subtree on the UI thread.
  local scopeList = {}
  for file in pairs(data.files) do
    table.insert(scopeList, file)
  end

  local newFiles = false
  local finalFiles = {}
  -- An empty scope would make filesChecksums() fall back to scanning "/".
  local localFiles = {}
  if #scopeList > 0 then
    localFiles = g_resources.filesChecksums(scopeList)
  end
  local toUpdate = {}
  local toUpdateFiles = {}
  -- keep all files or files from data/things
  for file, checksum in pairs(localFiles) do
    if keepCurrentFiles or string.find(file, "data/things") then
      table.insert(finalFiles, file)
    end
  end

  -- update files
  for file, checksum in pairs(data.files) do
    table.insert(finalFiles, file)
    if not localFiles[file] or semZeros(localFiles[file]) ~= semZeros(checksum) then
      table.insert(toUpdate, { file, checksum })
      table.insert(toUpdateFiles, file)
      newFiles = true
    end
  end

  -- update binary
  local binary = nil
  if type(data.binary) == "table" 
    and type(data.binary.file) == "string" and data.binary.file:len() > 1 
    and type(data.binary.checksum) == "string" and data.binary.checksum:len() > 0 then
    local selfChecksum = g_resources.selfChecksum()
    if selfChecksum:len() > 0 and selfChecksum ~= data.binary.checksum then
      binary = data.binary.file
      table.insert(toUpdate, { binary, data.binary.checksum })
    end
  end

  if #toUpdate == 0 then -- nothing to update
    updaterWindow.mainProgress:setPercent(100)
    scheduledEvent = scheduleEvent(Updater.abort, 20)
    return
  end

  -- update of some files require full client restart
  local forceRestart = false
  local reloadModules = false
  local forceRestartPattern = { "init.lua", "corelib", "updater", "otmod" }
  for _, file in ipairs(toUpdate) do
    for __, pattern in ipairs(forceRestartPattern) do
      if string.find(file[1], pattern) then
        forceRestart = true
      end
      if not string.find(file[1], "data/things") then
        reloadModules = true
      end
    end
  end

  updaterWindow.status:setText(tr("Updating %i files", #toUpdate))
  updaterWindow.mainProgress:setPercent(0)
  updaterWindow.downloadProgress:setPercent(0)
  updaterWindow.downloadProgress:show()
  updaterWindow.downloadStatus:show()
  if updaterWindow.changeUrlButton then
    updaterWindow.changeUrlButton:hide()
  end

  downloadFiles(data["url"], toUpdate, 1, 0, function()
    updaterWindow.status:setText(tr("Updating client (may take few seconds)"))
    updaterWindow.mainProgress:setPercent(100)
    updaterWindow.downloadProgress:hide()
    updaterWindow.downloadStatus:hide()
    scheduledEvent = scheduleEvent(function()
      local restart = binary or (not loadModulesFunction and reloadModules) or forceRestart
      if newFiles then
        g_resources.updateFiles(toUpdateFiles, not restart)
      end

      if binary then
        g_resources.updateExecutable(binary)
      end

      -- no celular sempre reabre: a tela de atualizacao ja carregou parte dos modulos antigos
      if restart or g_platform.isMobile() then
        g_app.restart()
      else
        if reloadModules then
          g_textures.clearCache()
          g_modules.reloadModules()
        end
        Updater.abort()
      end
    end, 100)
  end)
end

-- public functions
function Updater.init(loadModulesFunc)
  g_logger.setOnLog(onLog)
  loadModulesFunction = loadModulesFunc
  Updater.check()
end

function Updater.terminate()
  loadModulesFunction = nil
  Updater.abort(true)
end

function Updater.abort(terminate)
  HTTP.cancel(httpOperationId)
  removeEvent(scheduledEvent)
  updaterPaused = false
  resumeUpdaterProgress = nil
  if changeUrlDialog then
    local dialog = changeUrlDialog
    changeUrlDialog = nil
    dialog:destroy()
  end
  if updaterWindow then
    updaterWindow:destroy()
    updaterWindow = nil
  end
  loadModules()
  if not terminate then
    signalcall(g_app.onUpdateFinished, g_app)
  end
end

function Updater.check(args)
  if updaterWindow then return end

  updaterPaused = false
  updaterProgress = 0
  resumeUpdaterProgress = nil

  updaterWindow = g_ui.displayUI('updater')
  updaterWindow:show()
  updaterWindow:focus()
  updaterWindow:raise()

  local updateData = nil
  local allowCustomServers = ALLOW_CUSTOM_SERVERS or false
  -- Mobile clients with custom servers get some time to set the updater URL.
  local canWaitForCustomUrl = g_platform.isMobile() and allowCustomServers and loadModulesFunction
  local function progressUpdater(value)
    removeEvent(scheduledEvent)
    scheduledEvent = nil
    if updaterPaused then
      updaterProgress = value
      return
    end
    updaterProgress = value
    if value == 100 then
      return Updater.error(tr("Timeout"))
    end
    if updateData and (value > 60 or not canWaitForCustomUrl) then -- gives 6s to set custom updater for mobile version
      return updateFiles(updateData)
    end
    scheduledEvent = scheduleEvent(function() progressUpdater(value + 1) end, 100)
    updaterWindow.mainProgress:setPercent(value)
  end
  resumeUpdaterProgress = function()
    if not updaterPaused or not updaterWindow then return end
    updaterPaused = false
    progressUpdater(updaterProgress)
  end
  progressUpdater(0)

  if Services.updater:find('%.json$') then
    httpOperationId = comTempo(TEMPO_MANIFESTO, function() return HTTP.getJSON(Services.updater, function(data, err)
      if not updaterWindow then return end
      if err or type(data) ~= 'table' or type(data.pasta) ~= 'string' then
        return Updater.error(err or 'manifesto invalido')
      end
      local base = Services.updater:gsub('/[^/]*$', '')
      data.url = base .. '/' .. data.pasta
      if data.nativo ~= nativoLocal() then
        return Updater.pedirApk(base .. '/' .. (data.apk or 'fusion-legacy.apk'))
      end
      updateData = data
    end) end)
    return
  end

  httpOperationId = HTTP.postJSON(Services.updater, {
    version = g_app.getBuildRevision(),
    build = g_app.getVersion(),
    os = g_app.getOs(),
    platform = g_window.getPlatformType(),
    args = args or {}
  }, function(data, err)
    if err then
      return Updater.error(err)
    end
    updateData = data
  end)
end

-- O patch so troca dados e Lua. Quando a parte nativa (C++/Kotlin) muda, e preciso instalar o APK novo.
function Updater.pedirApk(url)
  removeEvent(scheduledEvent)
  if not updaterWindow then return end
  updaterWindow:hide()
  local caixa
  local function continuar()
    if caixa then
      caixa:destroy()
      caixa = nil
    end
    Updater.abort()
  end
  local function baixar()
    g_platform.openUrl(url)
    continuar()
  end
  caixa = displayGeneralBox(tr('Update'), 'Esta atualiza\231\227o precisa de um APK novo.',
    { { text = 'Baixar', callback = baixar }, { text = 'Agora n\227o', callback = continuar } }, baixar, continuar)
end

function Updater.error(message)
  removeEvent(scheduledEvent)
  if not updaterWindow then return end
  -- no celular, sem o servidor de atualizacoes o jogo abre assim mesmo
  if g_platform.isMobile() then
    g_logger.warning('[updater] ' .. tostring(message))
    return Updater.abort()
  end
  displayErrorBox(tr("Updater Error"), message).onOk = function()
    Updater.abort()
  end
end

-- TODO: [MOBILE-TEST] Mobile testing required for changeUrl functionality.
-- The button is hidden on mobile; keep the flow disabled there until the
-- manual checklist below is verified.
Updater.enableChangeUrl = not g_platform.isMobile()

-- Test Checklist for changeUrl on mobile:
-- [ ] 1. Verify dialog opens correctly on mobile screen sizes
-- [ ] 2. Test TextEdit input works with mobile keyboard
-- [ ] 3. Confirm OK button saves the URL unchanged and restarts updater
-- [ ] 4. Confirm Restart button restarts updater without changing URL
-- [ ] 5. Verify dialog closes properly when buttons are clicked
-- [ ] 6. Test with valid and invalid URLs (missing the http:// or https:// scheme)
-- [ ] 7. Verify update process cancellation works correctly

function Updater.changeUrl()
  if not updaterWindow or changeUrlDialog then
    return
  end

  -- Guard: only allow if feature flag is enabled
  if not Updater.enableChangeUrl then
    g_logger.warning("Updater.changeUrl is disabled. Set Updater.enableChangeUrl = true to enable.")
    return
  end

  -- Mobile testing is still pending; never expose the flow there.
  if g_platform.isMobile() then
    g_logger.warning("Updater.changeUrl is not available on mobile until the manual test checklist is verified.")
    return
  end

  local dialog = g_ui.createWidget('ChangeUrlDialog', rootWidget)
  changeUrlDialog = dialog
  updaterPaused = true
  removeEvent(scheduledEvent)
  scheduledEvent = nil
  dialog.onEscape = function()
    dialog:destroy()
  end
  dialog.onDestroy = function()
    if changeUrlDialog == dialog then
      changeUrlDialog = nil
      if updaterPaused and resumeUpdaterProgress then
        resumeUpdaterProgress()
      end
    end
  end
  local textEdit = dialog:recursiveGetChildById('urlInput')
  textEdit:setText(Services.updater or '')
  local okButton = dialog:recursiveGetChildById('okButton')
  okButton.onClick = function()
    local newUrl = textEdit:getText()
    newUrl = newUrl and newUrl:match("^%s*(.-)%s*$") or ""
    if newUrl:match("^https?://[^%s/]+[^%s]*$") then
      -- Cancel current update process before restarting with new URL
      updaterPaused = false
      removeEvent(scheduledEvent)
      HTTP.cancel(httpOperationId)
      Services.updater = newUrl
      dialog:destroy()
      -- Restart updater with new URL
      if updaterWindow then
        updaterWindow:destroy()
        updaterWindow = nil
      end
      Updater.check()
    end
  end

  local restartButton = dialog:recursiveGetChildById('restartButton')
  restartButton.onClick = function()
    -- Cancel current update process before restarting
    updaterPaused = false
    removeEvent(scheduledEvent)
    HTTP.cancel(httpOperationId)
    dialog:destroy()
    if updaterWindow then
      updaterWindow:destroy()
      updaterWindow = nil
    end
    -- Restart update process from beginning
    Updater.check()
  end

  dialog:show()
  dialog:focus()
  dialog:raise()
  textEdit:focus()
end
