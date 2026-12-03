package com.achou.giro

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import com.achou.giro.model.AuthRoute
import com.achou.giro.ui.screens.AuthScreensRouter
import com.achou.giro.ui.screens.DriverHomeScreen
import com.achou.giro.ui.screens.StoreHomeScreen
import com.achou.giro.ui.screens.WelcomeScreen
import com.achou.giro.ui.theme.GiroColors
import com.achou.giro.ui.theme.GiroTheme
import com.achou.giro.viewmodel.GiroAppViewModel
import kotlinx.coroutines.delay

class MainActivity : ComponentActivity() {
    private val vm: GiroAppViewModel by viewModels()

    override fun onStart() {
        super.onStart()
        vm.isAppInForeground = true
    }

    override fun onStop() {
        vm.isAppInForeground = false
        super.onStop()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            GiroTheme {
                var showSplash by remember { mutableStateOf(true) }

                LaunchedEffect(Unit) {
                    delay(750L)
                    showSplash = false
                }

                BackHandler(
                    enabled = vm.route !is AuthRoute.Welcome &&
                        vm.route !is AuthRoute.DriverHome &&
                        vm.route !is AuthRoute.StoreHome
                ) {
                    vm.goBack()
                }

                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(GiroColors.Background)
                ) {
                    when (vm.route) {
                        AuthRoute.Welcome -> WelcomeScreen(vm)
                        AuthRoute.DriverHome -> DriverHomeScreen(vm)
                        AuthRoute.StoreHome -> StoreHomeScreen(vm)
                        else -> key(vm.route) {
                            AuthScreensRouter(vm)
                        }
                    }

                    AnimatedVisibility(
                        visible = showSplash,
                        exit = fadeOut()
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxSize()
                                .background(GiroColors.Background),
                            contentAlignment = Alignment.Center
                        ) {
                            Image(
                                painter = painterResource(R.drawable.giro_logo),
                                contentDescription = "GIRO",
                                contentScale = ContentScale.Fit,
                                modifier = Modifier.height(34.dp)
                            )
                        }
                    }
                }
            }
        }
    }
}
