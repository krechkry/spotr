package cz.krechler.spotr

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import cz.krechler.spotr.ui.SpotrTheme

class MainActivity : ComponentActivity() {
    private val vm: SpotrViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent { SpotrTheme { SpotrApp(vm) } }
        handle(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handle(intent)
    }

    /** Spot links (`spotr://spot?<code>`, later `https://krechkry.github.io/spotr/spot?<code>`). Session Android 06. */
    private fun handle(intent: Intent?) {
        val id = intent?.data?.let { SpotLink.spotID(it.toString()) } ?: return
        vm.open(id)
    }
}
