package com.otclient

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.os.Process

/** Roda em outro processo: encerra o jogo e o abre de novo, para carregar os arquivos atualizados. */
class RestartActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val pid = intent.getIntExtra(EXTRA_PID, -1)
        if (pid > 0) Process.killProcess(pid)
        packageManager.getLaunchIntentForPackage(packageName)?.component?.let {
            startActivity(Intent.makeRestartActivityTask(it))
        }
        finish()
        Process.killProcess(Process.myPid())
    }

    companion object {
        const val EXTRA_PID = "pid"
    }
}
