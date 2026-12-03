package com.achou.giro.ui.screens

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.VolumeOff
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Map
import androidx.compose.material.icons.rounded.PowerSettingsNew
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.achou.giro.R
import com.achou.giro.model.DriverRideStatus
import com.achou.giro.model.RideOffer
import com.achou.giro.ui.components.GiroMapboxWebView
import com.achou.giro.ui.theme.GiroColors
import com.achou.giro.ui.theme.GiroPrimaryButton
import com.achou.giro.ui.theme.GiroSecondaryButton
import com.achou.giro.ui.theme.GiroSingleTextField
import com.achou.giro.ui.theme.formatCurrencyBr
import com.achou.giro.ui.theme.giroTextStyle
import com.achou.giro.viewmodel.GiroAppViewModel
import java.util.Locale

private enum class DriverTab(val title: String) {
    INICIO("Início"),
    CORRIDAS("Corridas"),
    PERFIL("Perfil")
}

@Composable
fun DriverHomeScreen(vm: GiroAppViewModel) {
    var selectedTab by remember { mutableStateOf(DriverTab.INICIO) }
    val userCoord by vm.permissions.userCoordinate.collectAsState()
    var voiceEnabled by remember { mutableStateOf(vm.voiceNavigator.isVoiceEnabled) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
            .navigationBarsPadding()
    ) {
        Box(modifier = Modifier.weight(1f)) {
            if (selectedTab == DriverTab.INICIO) {
                Box(modifier = Modifier.fillMaxSize()) {
                    val destPoint = when {
                        vm.activeRide != null -> if (vm.rideStage == "accepted") vm.activeRide?.pickupPoint else vm.activeRide?.dropoffPoint
                        vm.incomingOffer != null -> vm.incomingOffer?.pickupPoint
                        else -> null
                    }
                    GiroMapboxWebView(
                        coordinate = userCoord,
                        mapboxToken = vm.mapboxToken,
                        destinationCoordinate = destPoint,
                        interactive = true,
                        followDriver = vm.isDriverOnline || vm.activeRide != null,
                        modifier = Modifier.fillMaxSize()
                    )

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .statusBarsPadding()
                            .padding(horizontal = 14.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Row(
                            modifier = Modifier
                                .height(40.dp)
                                .clip(CircleShape)
                                .background(GiroColors.Background.copy(alpha = 0.90f))
                                .border(
                                    1.dp,
                                    if (vm.isDriverOnline) GiroColors.Accent.copy(alpha = 0.55f) else GiroColors.BorderStrong,
                                    CircleShape
                                )
                                .padding(start = 13.dp, end = if (vm.isDriverOnline) 6.dp else 13.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Image(
                                painter = painterResource(R.drawable.giro_logo),
                                contentDescription = "GIRO",
                                contentScale = ContentScale.Fit,
                                modifier = Modifier.height(14.dp)
                            )
                            Box(modifier = Modifier.width(1.dp).height(14.dp).background(GiroColors.BorderStrong))
                            Box(
                                modifier = Modifier
                                    .size(8.dp)
                                    .clip(CircleShape)
                                    .background(if (vm.isDriverOnline) GiroColors.Accent else GiroColors.TextSecondary)
                            )
                            Text(
                                text = if (vm.isDriverOnline) "Online" else "Offline",
                                style = giroTextStyle(13f, FontWeight.Bold, if (vm.isDriverOnline) GiroColors.TextPrimary else GiroColors.TextSecondary)
                            )
                            if (vm.isDriverOnline) {
                                Box(
                                    modifier = Modifier
                                        .size(28.dp)
                                        .clip(CircleShape)
                                        .background(GiroColors.Danger.copy(alpha = 0.14f))
                                        .clickable { vm.setDriverOnlineState(false) },
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(Icons.Rounded.PowerSettingsNew, contentDescription = "Ficar offline", tint = GiroColors.Danger, modifier = Modifier.size(15.dp))
                                }
                            }
                        }

                        Spacer(modifier = Modifier.weight(1f))

                        Box(
                            modifier = Modifier
                                .height(40.dp)
                                .clip(CircleShape)
                                .background(GiroColors.Background.copy(alpha = 0.88f))
                                .border(1.dp, GiroColors.BorderStrong, CircleShape)
                                .padding(horizontal = 14.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                formatCurrencyBr(vm.driverTodayEarnings),
                                style = giroTextStyle(13.5f, FontWeight.ExtraBold, GiroColors.Accent)
                            )
                        }

                        Box(
                            modifier = Modifier
                                .size(40.dp)
                                .clip(CircleShape)
                                .background(GiroColors.Background.copy(alpha = 0.88f))
                                .border(
                                    1.dp,
                                    if (voiceEnabled) GiroColors.Accent.copy(alpha = 0.45f) else GiroColors.BorderStrong,
                                    CircleShape
                                )
                                .clickable { voiceEnabled = vm.voiceNavigator.toggleVoice() },
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = if (voiceEnabled) Icons.AutoMirrored.Rounded.VolumeUp else Icons.AutoMirrored.Rounded.VolumeOff,
                                contentDescription = "Narração",
                                tint = if (voiceEnabled) GiroColors.Accent else GiroColors.TextSecondary,
                                modifier = Modifier.size(17.dp)
                            )
                        }
                    }

                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .widthIn(max = 540.dp)
                            .fillMaxWidth()
                            .imePadding()
                            .padding(horizontal = 12.dp, vertical = 14.dp)
                    ) {
                        val offer = vm.incomingOffer
                        val ride = vm.activeRide
                        when {
                            offer != null && ride == null -> DriverIncomingOfferCard(vm, offer)
                            ride != null -> DriverActiveRideCard(vm, ride)
                            !vm.isDriverOnline -> {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(22.dp))
                                        .background(GiroColors.Sheet)
                                        .border(1.dp, GiroColors.BorderStrong, RoundedCornerShape(22.dp))
                                        .padding(horizontal = 18.dp, vertical = 16.dp),
                                    verticalArrangement = Arrangement.spacedBy(12.dp)
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .width(38.dp)
                                            .height(4.dp)
                                            .clip(CircleShape)
                                            .background(Color.White.copy(alpha = 0.18f))
                                            .align(Alignment.CenterHorizontally)
                                    )
                                    Text("Você está offline", style = giroTextStyle(19f, FontWeight.ExtraBold, GiroColors.TextPrimary))
                                    Text(
                                        "Fique disponível no mapa para receber chamadas de entregas das lojas.",
                                        style = giroTextStyle(13.5f, FontWeight.Normal, GiroColors.TextSecondary)
                                    )
                                    GiroPrimaryButton(title = "Ficar disponível", trailingIcon = null) {
                                        vm.setDriverOnlineState(true)
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                Box(modifier = Modifier.fillMaxSize()) {
                    if (selectedTab == DriverTab.CORRIDAS) DriverRidesScreen(vm)
                    else DriverProfileScreen(vm)

                    if (vm.isDriverOnline || vm.activeRide != null) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .statusBarsPadding()
                                .padding(horizontal = 14.dp, vertical = 10.dp)
                                .height(44.dp)
                                .clip(CircleShape)
                                .background(GiroColors.Sheet)
                                .border(1.dp, GiroColors.Accent.copy(alpha = 0.45f), CircleShape)
                                .padding(horizontal = 14.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(GiroColors.Accent))
                            Text(
                                text = if (vm.activeRide != null) "Corrida em andamento · ${vm.activeRide?.storeName.orEmpty()}" else "Você está online · Aguardando corridas",
                                style = giroTextStyle(13f, FontWeight.Bold, GiroColors.TextPrimary),
                                modifier = Modifier.weight(1f),
                                maxLines = 1
                            )
                            Box(
                                modifier = Modifier
                                    .height(28.dp)
                                    .clip(CircleShape)
                                    .background(GiroColors.Accent)
                                    .clickable { selectedTab = DriverTab.INICIO }
                                    .padding(horizontal = 10.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Text("Abrir mapa", style = giroTextStyle(12f, FontWeight.Bold, GiroColors.Background))
                            }
                        }
                    }

                    val offer = vm.incomingOffer
                    if (offer != null && vm.activeRide == null) {
                        Box(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .widthIn(max = 540.dp)
                            .fillMaxWidth()
                            .imePadding()
                            .padding(horizontal = 12.dp, vertical = 14.dp)
                    ) {
                            DriverIncomingOfferCard(vm, offer)
                        }
                    }
                }
            }
        }

        HorizontalDivider(color = GiroColors.Hairline)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(60.dp)
                .background(GiroColors.TabBar),
            verticalAlignment = Alignment.CenterVertically
        ) {
            DriverTab.entries.forEach { tab ->
                val active = selectedTab == tab
                val icon = when (tab) {
                    DriverTab.INICIO -> Icons.Rounded.Map
                    DriverTab.CORRIDAS -> Icons.Rounded.CheckCircle
                    DriverTab.PERFIL -> Icons.Rounded.AccountCircle
                }
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .height(60.dp)
                        .clickable { selectedTab = tab },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center
                ) {
                    Icon(icon, contentDescription = tab.title, tint = if (active) GiroColors.Accent else GiroColors.TextSecondary, modifier = Modifier.size(21.dp))
                    Spacer(modifier = Modifier.height(3.dp))
                    Text(tab.title, style = giroTextStyle(11f, FontWeight.SemiBold, if (active) GiroColors.Accent else GiroColors.TextSecondary))
                }
            }
        }
    }
}

@Composable
private fun RideAddressRow(iconRes: Int, label: String, address: String, primary: Boolean) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Box(
            modifier = Modifier
                .size(34.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(GiroColors.Surface)
                .border(1.dp, GiroColors.Hairline, RoundedCornerShape(8.dp)),
            contentAlignment = Alignment.Center
        ) {
            Image(painter = painterResource(iconRes), contentDescription = label, modifier = Modifier.size(22.dp))
        }
        Column(verticalArrangement = Arrangement.spacedBy(1.dp)) {
            Text(label, style = giroTextStyle(11f, FontWeight.Bold, if (primary) GiroColors.Accent else GiroColors.TextSecondary))
            Text(address, style = giroTextStyle(13.5f, FontWeight.SemiBold, if (primary) GiroColors.TextPrimary else GiroColors.TextSecondary), maxLines = 2)
        }
    }
}

@Composable
private fun DriverIncomingOfferCard(vm: GiroAppViewModel, offer: RideOffer) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(GiroColors.Sheet)
            .border(1.dp, GiroColors.Accent.copy(alpha = 0.42f), RoundedCornerShape(22.dp))
            .padding(horizontal = 18.dp, vertical = 14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(
            modifier = Modifier.width(38.dp).height(4.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.18f)).align(Alignment.CenterHorizontally)
        )
        Row(verticalAlignment = Alignment.Top) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text("NOVA CORRIDA", style = giroTextStyle(11.5f, FontWeight.Bold, GiroColors.Accent))
                Text(offer.storeName, style = giroTextStyle(19f, FontWeight.ExtraBold, GiroColors.TextPrimary))
            }
            Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(formatCurrencyBr(offer.value), style = giroTextStyle(20f, FontWeight.ExtraBold, GiroColors.Accent))
                Text("${String.format(Locale("pt", "BR"), "%.1f", offer.km)} km · ${offer.payment}", style = giroTextStyle(12f, FontWeight.SemiBold, GiroColors.TextSecondary))
            }
        }
        RideAddressRow(R.drawable.illo_store, "RETIRADA", offer.pickupAddr, primary = true)
        RideAddressRow(R.drawable.illo_pin, "ENTREGA", offer.dropoffAddr, primary = false)
        vm.rideError?.let {
            Text(it, style = giroTextStyle(12.5f, FontWeight.SemiBold, GiroColors.Danger))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
            GiroSecondaryButton(title = "Recusar", modifier = Modifier.weight(1f), enabled = !vm.isProcessingRideAction) {
                vm.declineIncomingOffer(offer)
            }
            GiroPrimaryButton(
                title = if (vm.isProcessingRideAction) "Aceitando..." else "Aceitar",
                trailingIcon = null,
                modifier = Modifier.weight(1f),
                enabled = !vm.isProcessingRideAction
            ) {
                vm.acceptIncomingOffer(offer)
            }
        }
    }
}

@Composable
private fun DriverActiveRideCard(vm: GiroAppViewModel, ride: RideOffer) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(GiroColors.Sheet)
            .border(1.dp, GiroColors.BorderStrong, RoundedCornerShape(22.dp))
            .padding(horizontal = 18.dp, vertical = 14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Box(
            modifier = Modifier.width(38.dp).height(4.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.18f)).align(Alignment.CenterHorizontally)
        )
        Row(verticalAlignment = Alignment.Top) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(
                    when (vm.rideStage) {
                        "accepted" -> "INDO PARA RETIRADA"
                        "arrived" -> "NA LOJA"
                        else -> "EM ENTREGA"
                    },
                    style = giroTextStyle(11.5f, FontWeight.Bold, GiroColors.Accent)
                )
                Text("${ride.storeName} · ${ride.clientName}", style = giroTextStyle(18f, FontWeight.ExtraBold, GiroColors.TextPrimary))
            }
            Text(formatCurrencyBr(ride.value), style = giroTextStyle(17f, FontWeight.ExtraBold, GiroColors.Accent))
        }
        RideAddressRow(
            iconRes = if (vm.rideStage == "accepted") R.drawable.illo_store else R.drawable.illo_pin,
            label = if (vm.rideStage == "accepted") "RETIRADA" else "ENTREGA",
            address = if (vm.rideStage == "accepted") ride.pickupAddr else ride.dropoffAddr,
            primary = true
        )
        if (vm.rideStage == "started") {
            GiroSingleTextField(
                value = vm.confirmationCodeInput,
                onValueChange = { vm.confirmationCodeInput = it },
                placeholder = "Código de 4 dígitos do cliente",
                keyboardType = KeyboardType.Number,
                imeAction = ImeAction.Done,
                onSubmit = { vm.advanceActiveRide("completed", vm.confirmationCodeInput) }
            )
        }
        vm.rideError?.let {
            Text(it, style = giroTextStyle(12.5f, FontWeight.SemiBold, GiroColors.Danger))
        }
        when (vm.rideStage) {
            "accepted" -> GiroPrimaryButton(title = if (vm.isProcessingRideAction) "Atualizando..." else "Cheguei na loja", trailingIcon = null) {
                vm.advanceActiveRide("arrived")
            }
            "arrived" -> GiroPrimaryButton(title = if (vm.isProcessingRideAction) "Atualizando..." else "Iniciar entrega", trailingIcon = null) {
                vm.advanceActiveRide("started")
            }
            else -> GiroPrimaryButton(title = if (vm.isProcessingRideAction) "Finalizando..." else "Finalizar entrega", trailingIcon = null) {
                vm.advanceActiveRide("completed", vm.confirmationCodeInput)
            }
        }
    }
}

@Composable
private fun DriverRidesScreen(vm: GiroAppViewModel) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
            .statusBarsPadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp, vertical = 18.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp)
    ) {
        if (vm.isDriverOnline || vm.activeRide != null) Spacer(modifier = Modifier.height(48.dp))
        Text("Corridas", style = giroTextStyle(30f, FontWeight.ExtraBold, GiroColors.TextPrimary, (-0.7).sp))
        vm.driverRides.forEach { ride ->
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(ride.storeName, style = giroTextStyle(16f, FontWeight.Bold, GiroColors.TextPrimary), modifier = Modifier.weight(1f))
                    Text(
                        if (ride.status == DriverRideStatus.COMPLETED) formatCurrencyBr(ride.value) else ride.status.label,
                        style = giroTextStyle(14.5f, FontWeight.Bold, if (ride.status.isCancelled) GiroColors.Danger else GiroColors.Accent)
                    )
                }
                Text("${ride.clientName} · ${ride.dropoffAddress}", style = giroTextStyle(13f, FontWeight.Normal, GiroColors.TextSecondary))
                Text("${ride.dateText} · ${ride.payment}", style = giroTextStyle(12f, FontWeight.Medium, GiroColors.TextSecondary))
                Spacer(modifier = Modifier.height(8.dp))
                HorizontalDivider(color = GiroColors.Hairline)
            }
        }
    }
}

@Composable
private fun DriverProfileScreen(vm: GiroAppViewModel) {
    val acc = vm.authenticatedAccount
    var showEdit by remember { mutableStateOf(false) }
    var editName by remember { mutableStateOf(acc?.name.orEmpty()) }
    var editBike by remember { mutableStateOf(acc?.bikeType.orEmpty()) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
            .statusBarsPadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp, vertical = 18.dp),
        verticalArrangement = Arrangement.spacedBy(24.dp)
    ) {
        if (vm.isDriverOnline || vm.activeRide != null) Spacer(modifier = Modifier.height(48.dp))
        Text("Perfil", style = giroTextStyle(30f, FontWeight.ExtraBold, GiroColors.TextPrimary, (-0.7).sp))

        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Image(
                painter = painterResource(R.drawable.illo_user),
                contentDescription = null,
                modifier = Modifier.size(72.dp).clip(CircleShape).background(GiroColors.Surface)
            )
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(acc?.name ?: "Ciclista GIRO", style = giroTextStyle(20f, FontWeight.ExtraBold, GiroColors.TextPrimary))
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Icon(Icons.Rounded.Star, contentDescription = null, tint = GiroColors.StarYellow, modifier = Modifier.size(15.dp))
                    Text(acc?.rating?.let { String.format(Locale.getDefault(), "%.1f", it) } ?: "No ratings yet", style = giroTextStyle(13.5f, FontWeight.SemiBold, GiroColors.TextSecondary))
                }
                Text(
                    listOfNotNull(acc?.bikeType, acc?.bikeColor).joinToString(" · ").ifBlank { "Bicicleta urbana" },
                    style = giroTextStyle(13f, FontWeight.Medium, GiroColors.TextSecondary)
                )
            }
        }

        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text("Total ganho · 100% seu", style = giroTextStyle(13f, FontWeight.SemiBold, GiroColors.TextSecondary))
            Text(formatCurrencyBr(vm.driverTodayEarnings), style = giroTextStyle(36f, FontWeight.ExtraBold, GiroColors.Accent, (-0.9).sp))
        }

        GiroSecondaryButton(title = "Editar perfil") {
            editName = acc?.name.orEmpty()
            editBike = acc?.bikeType.orEmpty()
            showEdit = true
        }
        GiroSecondaryButton(title = "Sair da conta") {
            vm.logout()
        }
    }

    if (showEdit) {
        AlertDialog(
            onDismissRequest = { showEdit = false },
            containerColor = GiroColors.SurfaceElevated,
            title = { Text("Editar perfil", style = giroTextStyle(18f, FontWeight.Bold, GiroColors.TextPrimary)) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    GiroSingleTextField(value = editName, onValueChange = { editName = it }, placeholder = "Nome")
                    GiroSingleTextField(value = editBike, onValueChange = { editBike = it }, placeholder = "Modelo da bicicleta")
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    vm.updateProfileNames(name = editName, bikeInput = editBike)
                    showEdit = false
                }) { Text("Salvar", color = GiroColors.Accent) }
            },
            dismissButton = {
                TextButton(onClick = { showEdit = false }) { Text("Cancelar", color = GiroColors.TextSecondary) }
            }
        )
    }
}
