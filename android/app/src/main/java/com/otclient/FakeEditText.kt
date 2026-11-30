package com.otclient

import android.content.Context
import android.text.InputType
import android.util.AttributeSet
import android.view.KeyEvent
import android.view.View
import android.view.inputmethod.InputConnection
import android.view.inputmethod.EditorInfo

class FakeEditText : View, View.OnKeyListener {
    lateinit var ic: InputConnection

    // Campo de senha do jogo: o teclado nao guarda nem sugere o que foi digitado
    var hiddenText = false
    var onEnter: (() -> Unit)? = null

    init {
        isFocusableInTouchMode = true
        isFocusable = true
        setOnKeyListener(this)
    }

    constructor(context: Context?) : this(context, null)

    constructor(context: Context?, attrs: AttributeSet?) : this(context, attrs, -1)

    constructor(context: Context?, attrs: AttributeSet?, defStyleAttr: Int) : this(context, attrs, defStyleAttr, -1)

    constructor(context: Context?, attrs: AttributeSet?, defStyleAttr: Int, defStyleRes: Int) : super(context, attrs, defStyleAttr, defStyleRes)

    override fun onCheckIsTextEditor(): Boolean {
        return true
    }

    // This handles the hardware keyboard input
    override fun onKey(v: View, keyCode: Int, event: KeyEvent): Boolean {
        // Voltar, volume etc. continuam do Android
        if (event.isSystem) return false
        if (event.isPrintingKey) {
            if (event.action == KeyEvent.ACTION_DOWN && ::ic.isInitialized) {
                ic.commitText(event.unicodeChar.toChar().toString(), 1)
            }
            return true
        }
        if (event.action == KeyEvent.ACTION_DOWN) {
            onNativeKeyDown(keyCode)
            return true
        } else if (event.action == KeyEvent.ACTION_UP) {
            onNativeKeyUp(keyCode)
            return true
        }
        return false
    }

    override fun onCreateInputConnection(outAttrs: EditorInfo): InputConnection {
        // Teclado simples, sem faixa de sugestoes e sem tomar a tela inteira com o celular deitado
        outAttrs.inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS or
            if (hiddenText) InputType.TYPE_TEXT_VARIATION_PASSWORD else InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD
        outAttrs.imeOptions = EditorInfo.IME_ACTION_DONE or EditorInfo.IME_FLAG_NO_EXTRACT_UI or
            EditorInfo.IME_FLAG_NO_FULLSCREEN
        return NativeInputConnection(this, true).also { ic = it }
    }

    fun enter() {
        onNativeKeyDown(KeyEvent.KEYCODE_ENTER)
        onNativeKeyUp(KeyEvent.KEYCODE_ENTER)
        onEnter?.invoke()
    }

    external fun onNativeKeyDown(keyCode: Int)
    external fun onNativeKeyUp(keyCode: Int)
}