package com.achou.giro.ui.screens

import android.content.Intent
import android.net.Uri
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
import androidx.compose.foundation.layout.heightIn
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
import androidx.compose.material.icons.rounded.Inventory2
import androidx.compose.material.icons.rounded.Map
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.Storefront
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.achou.giro.R
import com.achou.giro.model.StoreDeliveryPhase
import com.achou.giro.model.StoreDeliveryStatus
import com.achou.giro.ui.components.GiroMapboxWebView
import com.achou.giro.ui.theme.GiroBackButton
import com.achou.giro.ui.theme.GiroColors
import com.achou.giro.ui.theme.GiroPrimaryButton
import com.achou.giro.ui.theme.GiroSecondaryButton
import com.achou.giro.ui.theme.GiroSingleTextField
import com.achou.giro.ui.theme.giroTextStyle
import com.achou.giro.viewmodel.GiroAppViewModel

private enum class StoreTab(val title: String) {
    INICIO("Início"),
    ENTREGAS("Entregas"),
    PERFIL("Perfil")
}

@Composable
fun StoreHomeScreen(vm: GiroAppViewModel) {
    var selectedTab by remember { mutableStateOf(StoreTab.INICIO) }
    val userCoord by vm.permissions.userCoordinate.collectAsState()
    var voiceEnabled by remember { mutableStateOf(vm.voiceNavigator.isVoiceEnabled) }
    val storeTitle = vm.authenticatedAccount?.storeName ?: "Minha Loja"
    val context = LocalContext.current

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
            .navigationBarsPadding()
    ) {
        Box(modifier = Modifier.weight(1f)) {
            when (selectedTab) {
                StoreTab.INICIO -> {
                    val destQuery = if (vm.storePhase != StoreDeliveryPhase.IDLE && vm.storePhase != StoreDeliveryPhase.DELIVERED) {
                        vm.activeStoreDelivery?.address ?: vm.dropoffAddress.takeIf { it.trim().length >= 4 }
                    } else null

                    Box(modifier = Modifier.fillMaxSize()) {
                        GiroMapboxWebView(
                            coordinate = userCoord,
                            mapboxToken = vm.mapboxToken,
                            destinationQuery = destQuery,
                            interactive = true,
                            isSearching = vm.storePhase == StoreDeliveryPhase.SEARCHING,
                            modifier = Modifier.fillMaxSize()
                        )

                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .statusBarsPadding()
                                .padding(horizontal = 14.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Row(
                                modifier = Modifier
                                    .height(40.dp)
                                    .clip(CircleShape)
                                    .background(GiroColors.Background.copy(alpha = 0.88f))
                                    .border(1.dp, GiroColors.BorderStrong, CircleShape)
                                    .padding(horizontal = 13.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Image(painter = painterResource(R.drawable.giro_logo), contentDescription = "GIRO", contentScale = ContentScale.Fit, modifier = Modifier.height(14.dp))
                                Box(modifier = Modifier.width(1.dp).height(14.dp).background(GiroColors.BorderStrong))
                                Text(storeTitle, style = giroTextStyle(13f, FontWeight.Bold, GiroColors.TextPrimary), maxLines = 1)
                            }
                            Spacer(modifier = Modifier.weight(1f))
                            Box(
                                modifier = Modifier
                                    .size(40.dp)
                                    .clip(CircleShape)
                                    .background(GiroColors.Background.copy(alpha = 0.88f))
                                    .border(1.dp, if (voiceEnabled) GiroColors.Accent.copy(alpha = 0.45f) else GiroColors.BorderStrong, CircleShape)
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

                        Column(
                            modifier = Modifier
                                .align(Alignment.BottomCenter)
                                .widthIn(max = 540.dp)
                                .fillMaxWidth()
                                .imePadding()
                                .padding(horizontal = 12.dp, vertical = 14.dp)
                                .clip(RoundedCornerShape(22.dp))
                                .background(GiroColors.Sheet)
                                .border(1.dp, GiroColors.BorderStrong, RoundedCornerShape(22.dp))
                                .padding(horizontal = 18.dp, vertical = 14.dp)
                                .heightIn(max = 460.dp)
                                .verticalScroll(rememberScrollState()),
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Box(
                                modifier = Modifier.width(38.dp).height(4.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.18f)).align(Alignment.CenterHorizontally)
                            )

                            when (vm.storePhase) {
                                StoreDeliveryPhase.IDLE -> {
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(54.dp)
                                            .clip(RoundedCornerShape(14.dp))
                                            .background(GiroColors.Surface)
                                            .clickable { vm.storePhase = StoreDeliveryPhase.COMPOSING }
                                            .padding(horizontal = 16.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                                    ) {
                                        Icon(Icons.Rounded.Search, contentDescription = null, tint = GiroColors.Accent)
                                        Text("Para onde vai a entrega?", style = giroTextStyle(16f, FontWeight.Bold, GiroColors.TextPrimary))
                                    }
                                }
                                StoreDeliveryPhase.COMPOSING -> {
                                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                        GiroBackButton(onClick = { vm.storePhase = StoreDeliveryPhase.IDLE })
                                        Text("Nova entrega", style = giroTextStyle(18f, FontWeight.ExtraBold, GiroColors.TextPrimary))
                                    }
                                    GiroSingleTextField(value = vm.clientName, onValueChange = { vm.clientName = it }, placeholder = "Nome da cliente", capitalization = KeyboardCapitalization.Words)
                                    GiroSingleTextField(value = vm.clientWhatsapp, onValueChange = { vm.clientWhatsapp = it }, placeholder = "WhatsApp da cliente", keyboardType = KeyboardType.Phone)
                                    GiroSingleTextField(value = vm.dropoffAddress, onValueChange = { vm.dropoffAddress = it }, placeholder = "Endereço da cliente", capitalization = KeyboardCapitalization.Words)
                                    Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                                        listOf("Pix", "Dinheiro").forEach { method ->
                                            Text(
                                                method,
                                                style = giroTextStyle(14f, if (vm.paymentMethod == method) FontWeight.Bold else FontWeight.Medium, if (vm.paymentMethod == method) GiroColors.Accent else GiroColors.TextSecondary),
                                                modifier = Modifier.clickable { vm.paymentMethod = method }.padding(vertical = 4.dp)
                                            )
                                        }
                                    }
                                    vm.storeError?.let {
                                        Text(it, style = giroTextStyle(12.5f, FontWeight.SemiBold, GiroColors.Danger))
                                    }
                                    GiroPrimaryButton(
                                        title = "Chamar ciclista",
                                        trailingIcon = null,
                                        enabled = vm.clientName.isNotBlank() && vm.dropoffAddress.isNotBlank()
                                    ) { vm.callCyclist() }
                                }
                                StoreDeliveryPhase.SEARCHING -> {
                                    LinearProgressIndicator(
                                        color = GiroColors.Accent,
                                        trackColor = Color.White.copy(alpha = 0.1f),
                                        modifier = Modifier.fillMaxWidth().height(3.5.dp).clip(CircleShape)
                                    )
                                    Text("Procurando ciclista próximo...", style = giroTextStyle(18f, FontWeight.ExtraBold, GiroColors.TextPrimary))
                                    Text("Enviando corrida para as bikes mais próximas da sua loja.", style = giroTextStyle(13.5f, FontWeight.Normal, GiroColors.TextSecondary))
                                    GiroSecondaryButton(title = "Cancelar busca") { vm.cancelStoreSearch() }
                                }
                                else -> {
                                    val del = vm.activeStoreDelivery
                                    if (del != null) {
                                        Row(verticalAlignment = Alignment.Top) {
                                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                                Text(
                                                    when (vm.storePhase) {
                                                        StoreDeliveryPhase.COMING_TO_STORE -> "Ciclista indo para a loja"
                                                        StoreDeliveryPhase.ARRIVED_AT_STORE -> "Na porta da loja"
                                                        StoreDeliveryPhase.OUT_FOR_DELIVERY -> "Saiu para entrega"
                                                        else -> "Entrega concluída"
                                                    },
                                                    style = giroTextStyle(12f, FontWeight.Bold, GiroColors.Accent)
                                                )
                                                Text(
                                                    when (vm.storePhase) {
                                                        StoreDeliveryPhase.COMING_TO_STORE -> "Está a ${vm.remainingMetersToStore} m de você"
                                                        StoreDeliveryPhase.ARRIVED_AT_STORE -> "Seu ciclista acabou de chegar"
                                                        StoreDeliveryPhase.OUT_FOR_DELIVERY -> "A caminho de ${del.clientName}"
                                                        else -> "Encomenda entregue!"
                                                    },
                                                    style = giroTextStyle(18f, FontWeight.ExtraBold, GiroColors.TextPrimary)
                                                )
                                            }
                                            Text("Cód. ${del.code}", style = giroTextStyle(13f, FontWeight.Bold, GiroColors.TextPrimary))
                                        }
                                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                            Image(painter = painterResource(R.drawable.illo_user), contentDescription = null, modifier = Modifier.size(40.dp))
                                            Column(modifier = Modifier.weight(1f)) {
                                                Text(del.riderName, style = giroTextStyle(15.5f, FontWeight.Bold, GiroColors.TextPrimary))
                                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                                    Icon(Icons.Rounded.Star, contentDescription = null, tint = GiroColors.StarYellow, modifier = Modifier.size(13.dp))
                                                    Text("${vm.acceptedDriverRating} · ${vm.acceptedDriverBikeModel}", style = giroTextStyle(12.5f, FontWeight.Medium, GiroColors.TextSecondary), maxLines = 1)
                                                }
                                            }
                                            Image(painter = painterResource(R.drawable.illo_bike), contentDescription = null, modifier = Modifier.size(44.dp))
                                            if (del.clientWhatsapp.isNotBlank()) {
                                                Box(
                                                    modifier = Modifier
                                                        .height(30.dp)
                                                        .clip(CircleShape)
                                                        .border(1.dp, GiroColors.BorderStrong, CircleShape)
                                                        .clickable {
                                                            val url = "https://wa.me/55${del.clientWhatsapp}"
                                                            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                                                        }
                                                        .padding(horizontal = 10.dp),
                                                    contentAlignment = Alignment.Center
                                                ) {
                                                    Text("WhatsApp", style = giroTextStyle(12f, FontWeight.SemiBold, GiroColors.TextPrimary))
                                                }
                                            }
                                        }
                                        when (vm.storePhase) {
                                            StoreDeliveryPhase.COMING_TO_STORE -> GiroSecondaryButton(title = "Confirmar que o ciclista chegou") { vm.confirmRiderArrivedAtStore() }
                                            StoreDeliveryPhase.ARRIVED_AT_STORE -> GiroPrimaryButton(title = "Iniciar entrega", trailingIcon = null) { vm.startStoreDeliveryToCustomer() }
                                            StoreDeliveryPhase.OUT_FOR_DELIVERY -> GiroSecondaryButton(title = "Marcar como entregue") { vm.completeStoreDelivery() }
                                            StoreDeliveryPhase.DELIVERED -> GiroPrimaryButton(title = "Nova entrega", trailingIcon = null) { vm.resetStoreToIdle() }
                                            else -> Unit
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                StoreTab.ENTREGAS -> {
                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .statusBarsPadding()
                            .verticalScroll(rememberScrollState())
                            .padding(horizontal = 24.dp, vertical = 18.dp),
                        verticalArrangement = Arrangement.spacedBy(16.dp)
                    ) {
                        Text("Entregas", style = giroTextStyle(30f, FontWeight.ExtraBold, GiroColors.TextPrimary, (-0.7).sp))
                        if (vm.storeDeliveries.isEmpty()) {
                            Text("Nenhuma entrega solicitada ainda.", style = giroTextStyle(14.5f, FontWeight.Normal, GiroColors.TextSecondary))
                        }
                        vm.storeDeliveries.forEach { item ->
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Row(modifier = Modifier.fillMaxWidth()) {
                                    Text("${item.clientName} · Cód. ${item.code}", style = giroTextStyle(16f, FontWeight.Bold, GiroColors.TextPrimary), modifier = Modifier.weight(1f))
                                    Text(
                                        item.status.label,
                                        style = giroTextStyle(13f, FontWeight.Bold, if (item.status == StoreDeliveryStatus.ENTREGUE) GiroColors.Accent else GiroColors.TextSecondary)
                                    )
                                }
                                Text(item.address, style = giroTextStyle(13f, FontWeight.Normal, GiroColors.TextSecondary))
                                Text("${item.dateText} · ${item.payment}", style = giroTextStyle(12f, FontWeight.Medium, GiroColors.TextSecondary))
                                Spacer(modifier = Modifier.height(6.dp))
                                HorizontalDivider(color = GiroColors.Hairline)
                            }
                        }
                    }
                }
                StoreTab.PERFIL -> {
                    val acc = vm.authenticatedAccount
                    var showEdit by remember { mutableStateOf(false) }
                    var editStore by remember { mutableStateOf(acc?.storeName.orEmpty()) }
                    var editAddr by remember { mutableStateOf(acc?.storeAddress.orEmpty()) }

                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .statusBarsPadding()
                            .verticalScroll(rememberScrollState())
                            .padding(horizontal = 24.dp, vertical = 18.dp),
                        verticalArrangement = Arrangement.spacedBy(24.dp)
                    ) {
                        Text("Perfil", style = giroTextStyle(30f, FontWeight.ExtraBold, GiroColors.TextPrimary, (-0.7).sp))
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                            Image(painter = painterResource(R.drawable.illo_store), contentDescription = null, modifier = Modifier.size(72.dp).clip(CircleShape).background(GiroColors.Surface))
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text(storeTitle, style = giroTextStyle(20f, FontWeight.ExtraBold, GiroColors.TextPrimary))
                                Text("Resp.: ${acc?.name ?: "Responsável"}", style = giroTextStyle(13.5f, FontWeight.Medium, GiroColors.TextSecondary))
                                Text(acc?.storeAddress ?: "Endereço da loja", style = giroTextStyle(13f, FontWeight.Normal, GiroColors.TextSecondary))
                            }
                        }
                        Column {
                            Text("Entregas realizadas pela loja", style = giroTextStyle(13f, FontWeight.SemiBold, GiroColors.TextSecondary))
                            Text(
                                "${vm.storeDeliveries.count { it.status == StoreDeliveryStatus.ENTREGUE }}",
                                style = giroTextStyle(34f, FontWeight.ExtraBold, GiroColors.Accent, (-0.8).sp)
                            )
                        }
                        GiroSecondaryButton(title = "Editar perfil") {
                            editStore = acc?.storeName.orEmpty()
                            editAddr = acc?.storeAddress.orEmpty()
                            showEdit = true
                        }
                        GiroSecondaryButton(title = "Sair da conta") { vm.logout() }
                    }

                    if (showEdit) {
                        AlertDialog(
                            onDismissRequest = { showEdit = false },
                            containerColor = GiroColors.SurfaceElevated,
                            title = { Text("Editar loja", style = giroTextStyle(18f, FontWeight.Bold, GiroColors.TextPrimary)) },
                            text = {
                                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                    GiroSingleTextField(value = editStore, onValueChange = { editStore = it }, placeholder = "Nome da loja")
                                    GiroSingleTextField(value = editAddr, onValueChange = { editAddr = it }, placeholder = "Endereço")
                                }
                            },
                            confirmButton = {
                                TextButton(onClick = {
                                    vm.updateProfileNames(name = acc?.name.orEmpty(), storeNameInput = editStore, storeAddrInput = editAddr)
                                    showEdit = false
                                }) { Text("Salvar", color = GiroColors.Accent) }
                            },
                            dismissButton = {
                                TextButton(onClick = { showEdit = false }) { Text("Cancelar", color = GiroColors.TextSecondary) }
                            }
                        )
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
            StoreTab.entries.forEach { tab ->
                val active = selectedTab == tab
                val icon = when (tab) {
                    StoreTab.INICIO -> Icons.Rounded.Map
                    StoreTab.ENTREGAS -> Icons.Rounded.Inventory2
                    StoreTab.PERFIL -> Icons.Rounded.Storefront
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
