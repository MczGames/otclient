package com.otclient

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.view.View
import android.view.inputmethod.InputMethodManager
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.TextView
import androidx.core.view.isVisible

class AndroidManager(
    private val context: Context,
    private val editText: FakeEditText,
    private val previewContainer: View,
    private val previewText: TextView,
    private val pasteButton: ImageButton,
    private val copyButton: ImageButton,
    closeButton: View,
    okButton: View,
    private val onKeyboardClosed: () -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper())
    private var isImeVisible = false
    private var shouldShowPreview = false
    private var pendingPreviewText: String = ""
    private var imeHeight: Int = 0

    // Widget position from C++ (in game pixels, maps 1:1 to screen pixels)
    private var widgetX: Int = -1
    private var widgetY: Int = -1
    private var widgetW: Int = -1
    private var widgetH: Int = -1

    // Depois do OK: se o jogo passou para outro campo (e-mail -> senha) o teclado fica; senao, fecha.
    private var retargeted = false
    private fun closeAfterEnter() {
        retargeted = false
        handler.postDelayed({ if (!retargeted) hideSoftKeyboard() }, 150L)
    }

    // O jogo tirou o foco do campo: fecha o teclado se nenhum outro campo pegar o foco em seguida
    private val closeIfUnused = Runnable { if (!shouldShowPreview) hideSoftKeyboard() }

    init {
        closeButton.setOnClickListener { hideSoftKeyboard() }
        okButton.setOnClickListener { editText.enter() }
        editText.onEnter = ::closeAfterEnter

        pasteButton.setOnClickListener {
            val clipText = getClipboardText()
            if (clipText.isNotEmpty() && editText.visibility == View.VISIBLE) {
                try {
                    editText.ic.commitText(clipText, 1)
                } catch (_: Exception) { }
            }
        }

        copyButton.setOnClickListener {
            if (editText.visibility == View.VISIBLE) {
                try {
                    val text = pendingPreviewText
                    if (text.isNotEmpty()) {
                        setClipboardText(text)
                    }
                } catch (_: Exception) { }
            }
        }
    }

    /*
     * Methods called from JNI
     */

    fun showSoftKeyboard() {
        handler.post {
            editText.visibility = View.VISIBLE
            editText.requestFocus()
            val imm = editText.context.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
            imm.showSoftInput(editText, 0)
        }
    }

    fun hideSoftKeyboard() {
        handler.post {
            editText.visibility = View.INVISIBLE
            val imm = editText.context.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
            imm.hideSoftInputFromWindow(editText.windowToken, 0)
            hidePreviewInternal(clearText = false)
        }
    }

    fun showInputPreview(text: String, widgetX: Int, widgetY: Int, widgetW: Int, widgetH: Int, hidden: Boolean) {
        handler.post {
            handler.removeCallbacks(closeIfUnused)
            retargeted = true
            if (editText.hiddenText != hidden) {
                editText.hiddenText = hidden
                val imm = editText.context.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
                imm.restartInput(editText)
            }
            pendingPreviewText = text
            this.widgetX = widgetX
            this.widgetY = widgetY
            this.widgetW = widgetW
            this.widgetH = widgetH
            shouldShowPreview = true
            if (isImeVisible) showPreviewInternal()
        }
    }

    fun updateInputPreview(text: String) {
        handler.post {
            pendingPreviewText = text
            if (shouldShowPreview && isImeVisible) showPreviewInternal(animate = false)
        }
    }

    fun hideInputPreview() {
        handler.post {
            shouldShowPreview = false
            handler.removeCallbacks(closeIfUnused)
            handler.postDelayed(closeIfUnused, 300L)
            pendingPreviewText = ""
            widgetX = -1
            widgetY = -1
            widgetW = -1
            widgetH = -1
            hidePreviewInternal(clearText = true)
        }
    }

    fun onImeVisibilityChanged(visible: Boolean, imeHeight: Int) {
        handler.post {
            isImeVisible = visible
            this.imeHeight = imeHeight
            if (visible) {
                if (shouldShowPreview) showPreviewInternal()
            } else {
                hidePreviewInternal(clearText = false)
                onKeyboardClosed()
            }
        }
    }

    fun openUrl(url: String) {
        handler.post {
            try {
                context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (_: ActivityNotFoundException) { }
        }
    }

    // Reabre o jogo depois de uma atualizacao (ver RestartActivity)
    fun restartApp() {
        handler.post {
            context.startActivity(
                Intent(context, RestartActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    .putExtra(RestartActivity.EXTRA_PID, Process.myPid())
            )
        }
    }

    fun getDisplayDensity(): Float = context.resources.displayMetrics.density

    fun getClipboardText(): String {
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val clip = clipboard.primaryClip ?: return ""
        if (clip.itemCount == 0) return ""
        return clip.getItemAt(0).coerceToText(context).toString()
    }

    fun setClipboardText(text: String) {
        handler.post {
            val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            clipboard.setPrimaryClip(ClipData.newPlainText("OTClient", text))
            // Refresh paste button visibility after clipboard change
            pasteButton.visibility = View.VISIBLE
        }
    }

    external fun nativeInit()
    external fun nativeSetAudioEnabled(enabled: Boolean)

    private fun showPreviewInternal(animate: Boolean = true) {
        previewContainer.animate().cancel()

        // Update text and visibility
        val hasText = pendingPreviewText.isNotEmpty()
        previewText.text = pendingPreviewText
        previewText.visibility = View.VISIBLE // ocupa o meio da barra mesmo vazio

        // Show/hide copy based on content
        copyButton.visibility = if (hasText) View.VISIBLE else View.GONE

        // Show/hide paste based on clipboard content
        val hasClip = getClipboardText().isNotEmpty()
        pasteButton.visibility = if (hasClip) View.VISIBLE else View.GONE

        if (!previewContainer.isVisible) {
            previewContainer.alpha = if (animate) 0f else 1f
            previewContainer.isVisible = true
        }

        // Position after making visible so measurement works
        previewContainer.post { positionNearWidget() }

        if (animate && previewContainer.alpha < 1f) {
            previewContainer.animate()
                .alpha(1f)
                .setDuration(120L)
                .start()
        }
    }

    // Barra da largura da tela, colada em cima do teclado: fechar, texto, colar/copiar e OK sempre a mao.
    private fun positionNearWidget() {
        val parent = previewContainer.parent as? View ?: return
        val params = previewContainer.layoutParams as? FrameLayout.LayoutParams ?: return
        val height = previewContainer.height.takeIf { it > 0 } ?: return
        val location = IntArray(2)
        parent.getLocationInWindow(location)
        val windowHeight = parent.rootView.height
        params.topMargin = (windowHeight - imeHeight - height - location[1]).coerceIn(0, windowHeight)
        params.marginStart = 0
        previewContainer.layoutParams = params
    }

    private fun hidePreviewInternal(animate: Boolean = true, clearText: Boolean) {
        previewContainer.animate().cancel()
        if (!previewContainer.isVisible) {
            if (clearText) previewText.text = ""
            return
        }

        val cleanup = {
            previewContainer.isVisible = false
            previewContainer.alpha = 1f
            if (clearText) previewText.text = ""
            // Reset position so it doesn't stick in a corner
            val params = previewContainer.layoutParams as? FrameLayout.LayoutParams
            if (params != null) {
                params.topMargin = 0
                params.marginStart = 0
                previewContainer.layoutParams = params
            }
        }

        if (animate) {
            previewContainer.animate()
                .alpha(0f)
                .setDuration(120L)
                .withEndAction(cleanup)
                .start()
        } else {
            cleanup()
        }
    }
}
