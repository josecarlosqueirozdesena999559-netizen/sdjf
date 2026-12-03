package com.achou.giro.ui.screens

import android.Manifest
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.achou.giro.R
import com.achou.giro.model.AccountRole
import com.achou.giro.model.AuthRoute
import com.achou.giro.model.BikeColorOption
import com.achou.giro.model.BikeType
import com.achou.giro.model.VerificationStatus
import com.achou.giro.ui.components.GiroLiveCameraCaptureStage
import com.achou.giro.ui.components.GiroMapboxWebView
import com.achou.giro.ui.theme.CpfCnpjVisualTransformation
import com.achou.giro.ui.theme.GiroBackButton
import com.achou.giro.ui.theme.GiroColors
import com.achou.giro.ui.theme.GiroPrimaryButton
import com.achou.giro.ui.theme.GiroSecondaryButton
import com.achou.giro.ui.theme.GiroSingleTextField
import com.achou.giro.ui.theme.GiroStepProgressBar
import com.achou.giro.ui.theme.giroTextStyle
import com.achou.giro.viewmodel.GiroAppViewModel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@Composable
fun WelcomeScreen(vm: GiroAppViewModel) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
    ) {
        GiroMapboxWebView(
            coordinate = null,
            mapboxToken = vm.mapboxToken,
            interactive = false,
            showOriginMarker = false,
            animateInitialZoom = false,
            modifier = Modifier.fillMaxSize()
        )

        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.verticalGradient(
                        0.0f to GiroColors.Background.copy(alpha = 0.08f),
                        0.48f to GiroColors.Background.copy(alpha = 0.45f),
                        0.68f to GiroColors.Background,
                        1.0f to GiroColors.Background
                    )
                )
        )

        BoxWithConstraints(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding(),
            contentAlignment = Alignment.TopCenter
        ) {
            val hPad = if (maxWidth < 360.dp) 18.dp else 24.dp
            val titleSize = if (maxWidth < 360.dp) 29f else 34f
            Column(
                modifier = Modifier
                    .widthIn(max = 540.dp)
                    .fillMaxSize()
                    .padding(horizontal = hPad),
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                Image(
                    painter = painterResource(R.drawable.giro_logo),
                    contentDescription = "GIRO",
                    contentScale = ContentScale.Fit,
                    modifier = Modifier
                        .padding(top = 14.dp)
                        .height(26.dp)
                )

                Column(
                    modifier = Modifier.padding(bottom = 18.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Text(
                        text = "Entregas locais\nde bicicleta.",
                        style = giroTextStyle(titleSize, FontWeight.ExtraBold, GiroColors.TextPrimary, (-0.8).sp)
                            .copy(lineHeight = (titleSize + 5f).sp)
                    )
                    Text(
                        text = "Lojas solicitam entregas rápidas e ciclistas recebem 100% do valor, sem taxas.",
                        style = giroTextStyle(15f, FontWeight.Normal, GiroColors.TextSecondary).copy(lineHeight = 21.sp),
                        modifier = Modifier.padding(bottom = 10.dp)
                    )
                    GiroPrimaryButton(title = "Entrar") {
                        vm.startLogin()
                    }
                    GiroSecondaryButton(title = "Criar conta") {
                        vm.startRegister()
                    }
                }
            }
        }
    }
}

@Composable
fun AuthStepScaffold(
    progress: Float?,
    title: String,
    subtitle: String,
    errorMessage: String?,
    primaryTitle: String?,
    primaryIcon: ImageVector? = Icons.AutoMirrored.Rounded.ArrowForward,
    primaryEnabled: Boolean = true,
    onBack: () -> Unit,
    onPrimary: (() -> Unit)? = null,
    content: @Composable () -> Unit
) {
    BoxWithConstraints(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
            .statusBarsPadding()
            .navigationBarsPadding()
            .imePadding(),
        contentAlignment = Alignment.TopCenter
    ) {
        val hPad = if (maxWidth < 360.dp) 18.dp else 24.dp
        val titleSize = if (maxWidth < 360.dp) 25f else 28f

        Column(
            modifier = Modifier
                .widthIn(max = 560.dp)
                .fillMaxSize()
                .padding(horizontal = hPad)
        ) {
            Column(
                verticalArrangement = Arrangement.spacedBy(16.dp),
                modifier = Modifier.padding(top = 8.dp, bottom = 22.dp)
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    GiroBackButton(onClick = onBack)
                    if (progress != null) {
                        GiroStepProgressBar(progress = progress, modifier = Modifier.weight(1f))
                    }
                }
            }

            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
            ) {
                Column(
                    modifier = Modifier.padding(bottom = 20.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(
                        text = title,
                        style = giroTextStyle(titleSize, FontWeight.ExtraBold, GiroColors.TextPrimary, (-0.6).sp)
                    )
                    Text(
                        text = subtitle,
                        style = giroTextStyle(15f, FontWeight.Normal, GiroColors.TextSecondary).copy(lineHeight = 20.sp)
                    )
                }

                content()

                if (!errorMessage.isNullOrBlank()) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Error,
                            contentDescription = null,
                            tint = GiroColors.Danger,
                            modifier = Modifier.size(16.dp)
                        )
                        Text(
                            text = errorMessage,
                            style = giroTextStyle(13f, FontWeight.SemiBold, GiroColors.Danger)
                        )
                    }
                }

                Spacer(modifier = Modifier.height(16.dp))
            }

            if (primaryTitle != null && onPrimary != null) {
                Box(modifier = Modifier.padding(top = 8.dp, bottom = 14.dp)) {
                    GiroPrimaryButton(
                        title = primaryTitle,
                        trailingIcon = primaryIcon,
                        enabled = primaryEnabled,
                        onClick = onPrimary
                    )
                }
            }
        }
    }
}

@Composable
fun AuthScreensRouter(vm: GiroAppViewModel) {
    when (val r = vm.route) {
        AuthRoute.LoginContact -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Entrar na sua conta",
            subtitle = "Informe seu e-mail ou telefone cadastrado.",
            errorMessage = vm.errorMessage,
            primaryTitle = "Continuar",
            onBack = { vm.goBack() },
            onPrimary = { vm.submitLoginContact() }
        ) {
            GiroSingleTextField(
                value = vm.loginContact,
                onValueChange = { vm.loginContact = it; vm.errorMessage = null },
                placeholder = "E-mail ou telefone",
                keyboardType = KeyboardType.Email,
                onSubmit = { vm.submitLoginContact() }
            )
        }

        AuthRoute.LoginPassword -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Digite sua senha",
            subtitle = "Entrando como ${vm.loginContact}",
            errorMessage = vm.errorMessage,
            primaryTitle = "Entrar",
            onBack = { vm.goBack() },
            onPrimary = { vm.submitLoginPassword() }
        ) {
            GiroSingleTextField(
                value = vm.loginPassword,
                onValueChange = { vm.loginPassword = it; vm.errorMessage = null },
                placeholder = "Sua senha",
                keyboardType = KeyboardType.Password,
                isPassword = true,
                imeAction = ImeAction.Done,
                onSubmit = { vm.submitLoginPassword() }
            )
        }

        AuthRoute.RegisterRole -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Como você vai usar o GIRO?",
            subtitle = "Escolha o tipo de conta para continuar.",
            errorMessage = vm.errorMessage,
            primaryTitle = null,
            onBack = { vm.goBack() }
        ) {
            Column {
                AccountRole.entries.forEach { role ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { vm.chooseRole(role) }
                            .padding(vertical = 18.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(16.dp)
                    ) {
                        Image(
                            painter = painterResource(
                                if (role == AccountRole.CYCLIST) R.drawable.illo_bike else R.drawable.illo_store
                            ),
                            contentDescription = null,
                            modifier = Modifier.size(54.dp)
                        )
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Text(role.title, style = giroTextStyle(16f, FontWeight.Bold, GiroColors.TextPrimary))
                            Text(role.subtitle, style = giroTextStyle(13.5f, FontWeight.Normal, GiroColors.TextSecondary))
                        }
                        Icon(
                            imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                            contentDescription = null,
                            tint = GiroColors.TextSecondary
                        )
                    }
                    HorizontalDivider(color = GiroColors.Hairline)
                }
            }
        }

        AuthRoute.RegisterStoreName -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Qual o nome da sua loja?",
            subtitle = "Como seu comércio aparece para os ciclistas.",
            errorMessage = vm.errorMessage,
            primaryTitle = "Continuar",
            onBack = { vm.goBack() },
            onPrimary = { vm.submitStoreName() }
        ) {
            GiroSingleTextField(
                value = vm.storeName,
                onValueChange = { vm.storeName = it; vm.errorMessage = null },
                placeholder = "Ex.: Padaria Central",
                capitalization = KeyboardCapitalization.Words,
                onSubmit = { vm.submitStoreName() }
            )
        }

        AuthRoute.RegisterName -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = if (vm.selectedRole == AccountRole.STORE) "Nome do responsável" else "Qual é o seu nome?",
            subtitle = if (vm.selectedRole == AccountRole.STORE) "Informe o nome completo do dono ou gerente da loja." else "Informe seu nome completo.",
            errorMessage = vm.errorMessage,
            primaryTitle = "Continuar",
            onBack = { vm.goBack() },
            onPrimary = { vm.submitName() }
        ) {
            GiroSingleTextField(
                value = vm.fullName,
                onValueChange = { vm.fullName = it; vm.errorMessage = null },
                placeholder = if (vm.selectedRole == AccountRole.STORE) "Nome completo do responsável" else "Nome completo",
                capitalization = KeyboardCapitalization.Words,
                onSubmit = { vm.submitName() }
            )
        }

        AuthRoute.RegisterDocument -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = if (vm.selectedRole == AccountRole.STORE) "CPF ou CNPJ" else "Qual é o seu CPF?",
            subtitle = "Usado apenas para validação segura do cadastro.",
            errorMessage = vm.errorMessage,
            primaryTitle = if (vm.isValidatingStep) "Validando..." else "Continuar",
            primaryEnabled = !vm.isValidatingStep,
            onBack = { vm.goBack() },
            onPrimary = { vm.submitDocument() }
        ) {
            GiroSingleTextField(
                value = vm.document,
                onValueChange = { vm.formatDocumentInput(it); vm.errorMessage = null },
                placeholder = "000.000.000-00",
                keyboardType = KeyboardType.Number,
                visualTransformation = CpfCnpjVisualTransformation(),
                onSubmit = { vm.submitDocument() }
            )
        }

        AuthRoute.RegisterBikeType -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Qual o tipo da sua bike?",
            subtitle = "Escolha o modelo que você usa nas entregas.",
            errorMessage = vm.errorMessage,
            primaryTitle = null,
            onBack = { vm.goBack() }
        ) {
            Column(modifier = Modifier.verticalScroll(rememberScrollState())) {
                BikeType.entries.forEach { type ->
                    val selected = vm.bikeType == type.label
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { vm.chooseBikeType(type) }
                            .padding(vertical = 16.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Text(
                                type.label,
                                style = giroTextStyle(16f, FontWeight.Bold, if (selected) GiroColors.Accent else GiroColors.TextPrimary)
                            )
                            Text(type.subtitle, style = giroTextStyle(13.5f, FontWeight.Normal, GiroColors.TextSecondary))
                        }
                        Icon(
                            imageVector = if (selected) Icons.Rounded.Check else Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                            contentDescription = null,
                            tint = if (selected) GiroColors.Accent else GiroColors.TextSecondary
                        )
                    }
                    HorizontalDivider(color = GiroColors.Hairline)
                }
            }
        }

        AuthRoute.RegisterBikeColor -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Qual a cor da bicicleta?",
            subtitle = "Selecione a cor principal para identificação.",
            errorMessage = vm.errorMessage,
            primaryTitle = null,
            onBack = { vm.goBack() }
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.verticalScroll(rememberScrollState())) {
                BikeColorOption.presets.chunked(2).forEach { pair ->
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                        pair.forEach { preset ->
                            val selected = vm.bikeColor.equals(preset.name, ignoreCase = true)
                            Row(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(GiroColors.Surface)
                                    .border(
                                        if (selected) 1.5.dp else 1.dp,
                                        if (selected) GiroColors.Accent else GiroColors.Hairline,
                                        RoundedCornerShape(14.dp)
                                    )
                                    .clickable { vm.chooseBikeColor(preset) }
                                    .padding(horizontal = 14.dp, vertical = 14.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(10.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(16.dp)
                                        .clip(CircleShape)
                                        .background(Color(preset.hex))
                                        .border(1.dp, Color.White.copy(alpha = 0.28f), CircleShape)
                                )
                                Text(
                                    preset.name,
                                    style = giroTextStyle(14.5f, FontWeight.Bold, if (selected) GiroColors.Accent else GiroColors.TextPrimary),
                                    modifier = Modifier.weight(1f)
                                )
                                if (selected) {
                                    Icon(Icons.Rounded.Check, contentDescription = null, tint = GiroColors.Accent, modifier = Modifier.size(16.dp))
                                }
                            }
                        }
                    }
                }
            }
        }

        AuthRoute.RegisterBikePhoto -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Foto da sua bicicleta",
            subtitle = "Use a câmera agora para mostrar sua bike inteira.",
            errorMessage = vm.errorMessage,
            primaryTitle = if (vm.bikePhoto != null) "Continuar" else null,
            onBack = { vm.goBack() },
            onPrimary = { vm.submitBikePhoto() }
        ) {
            GiroLiveCameraCaptureStage(
                useFrontCamera = false,
                capturedBitmap = vm.bikePhoto,
                onCaptured = { vm.bikePhoto = it },
                overlayHint = "Enquadre sua bike inteira",
                captureLabel = "Fotografar bicicleta"
            )
        }

        AuthRoute.RegisterFacialPhoto -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Reconhecimento facial",
            subtitle = "Centralize seu rosto no oval em um local iluminado.",
            errorMessage = vm.errorMessage,
            primaryTitle = if (vm.facialPhoto != null) "Continuar" else null,
            onBack = { vm.goBack() },
            onPrimary = { vm.submitFacialPhoto() }
        ) {
            GiroLiveCameraCaptureStage(
                useFrontCamera = true,
                capturedBitmap = vm.facialPhoto,
                onCaptured = { vm.facialPhoto = it },
                overlayHint = "Centralize seu rosto no oval",
                captureLabel = "Capturar rosto"
            )
        }

        AuthRoute.RegisterStoreAddress -> {
            val scope = rememberCoroutineScope()
            var isLocating by remember { mutableStateOf(false) }

            LaunchedEffect(Unit) {
                if (vm.storeAddress.isBlank()) {
                    isLocating = true
                    vm.permissions.fetchCurrentAddress()?.let { vm.storeAddress = it }
                    isLocating = false
                }
            }

            AuthStepScaffold(
                progress = vm.registerProgress,
                title = "Onde fica a loja?",
                subtitle = if (isLocating) "Buscando sua localização atual..." else "Endereço de retirada para os ciclistas.",
                errorMessage = vm.errorMessage,
                primaryTitle = "Continuar",
                onBack = { vm.goBack() },
                onPrimary = { vm.submitStoreAddress() }
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    GiroSingleTextField(
                        value = vm.storeAddress,
                        onValueChange = { vm.storeAddress = it; vm.errorMessage = null },
                        placeholder = "Rua, número e bairro",
                        capitalization = KeyboardCapitalization.Words,
                        onSubmit = { vm.submitStoreAddress() }
                    )
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .clickable {
                                scope.launch {
                                    isLocating = true
                                    vm.permissions.fetchCurrentAddress()?.let { vm.storeAddress = it }
                                    isLocating = false
                                }
                            }
                            .padding(vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        if (isLocating) {
                            CircularProgressIndicator(color = GiroColors.Accent, modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
                        } else {
                            Icon(Icons.Rounded.LocationOn, contentDescription = null, tint = GiroColors.Accent, modifier = Modifier.size(16.dp))
                        }
                        Text(
                            if (isLocating) "Localizando loja..." else "Usar minha localização atual",
                            style = giroTextStyle(13.5f, FontWeight.SemiBold, GiroColors.Accent)
                        )
                    }
                }
            }
        }

        AuthRoute.RegisterContact -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Seu e-mail ou telefone",
            subtitle = "Você vai usar este contato para entrar no app.",
            errorMessage = vm.errorMessage,
            primaryTitle = if (vm.isValidatingStep) "Validando..." else "Continuar",
            primaryEnabled = !vm.isValidatingStep,
            onBack = { vm.goBack() },
            onPrimary = { vm.submitRegisterContact() }
        ) {
            GiroSingleTextField(
                value = vm.registerContact,
                onValueChange = { vm.registerContact = it; vm.errorMessage = null },
                placeholder = "E-mail ou WhatsApp",
                keyboardType = KeyboardType.Email,
                onSubmit = { vm.submitRegisterContact() }
            )
        }

        AuthRoute.RegisterPassword -> AuthStepScaffold(
            progress = vm.registerProgress,
            title = "Crie uma senha",
            subtitle = "Use pelo menos 8 caracteres para proteger sua conta.",
            errorMessage = vm.errorMessage,
            primaryTitle = if (vm.isSubmittingRegistration) "Enviando..."
            else if (vm.selectedRole == AccountRole.CYCLIST) "Enviar para análise" else "Criar conta",
            primaryIcon = if (vm.selectedRole == AccountRole.CYCLIST) Icons.AutoMirrored.Rounded.ArrowForward else Icons.Rounded.Check,
            primaryEnabled = !vm.isSubmittingRegistration,
            onBack = { vm.goBack() },
            onPrimary = { vm.submitRegisterPassword() }
        ) {
            GiroSingleTextField(
                value = vm.registerPassword,
                onValueChange = { vm.registerPassword = it; vm.errorMessage = null },
                placeholder = "Mínimo 8 caracteres",
                keyboardType = KeyboardType.Password,
                isPassword = true,
                imeAction = ImeAction.Done,
                onSubmit = { vm.submitRegisterPassword() }
            )
        }

        AuthRoute.AnalysisPending -> AnalysisPendingScreen(vm)
        is AuthRoute.PermissionLocation -> LocationPermissionScreen(vm, r.isNewAccount)
        is AuthRoute.PermissionNotifications -> NotificationPermissionScreen(vm)
        else -> Unit
    }
}

@Composable
private fun AnalysisPendingScreen(vm: GiroAppViewModel) {
    val account = vm.authenticatedAccount
    val status = account?.verificationStatus ?: VerificationStatus.PENDING_ANALYSIS
    val scope = rememberCoroutineScope()

    LaunchedEffect(status) {
        while (status == VerificationStatus.PENDING_ANALYSIS) {
            vm.refreshVerificationStatus()
            delay(12_000L)
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 24.dp)
    ) {
        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
        ) {
            Image(
                painter = painterResource(R.drawable.giro_logo),
                contentDescription = "GIRO",
                contentScale = ContentScale.Fit,
                modifier = Modifier
                    .padding(top = 12.dp, bottom = 28.dp)
                    .height(22.dp)
            )

            Image(
                painter = painterResource(
                    when (status) {
                        VerificationStatus.APPROVED, VerificationStatus.REJECTED -> R.drawable.illo_shield
                        VerificationStatus.PENDING_ANALYSIS -> R.drawable.illo_camera
                    }
                ),
                contentDescription = null,
                modifier = Modifier.size(72.dp)
            )
            Spacer(modifier = Modifier.height(14.dp))
            Text(
                text = when (status) {
                    VerificationStatus.PENDING_ANALYSIS -> "Cadastro em análise"
                    VerificationStatus.APPROVED -> "Cadastro aprovado!"
                    VerificationStatus.REJECTED -> "Cadastro reprovado"
                },
                style = giroTextStyle(
                    28f,
                    FontWeight.ExtraBold,
                    if (status == VerificationStatus.REJECTED) GiroColors.Danger else GiroColors.TextPrimary,
                    (-0.6).sp
                )
            )
            Spacer(modifier = Modifier.height(8.dp))
            Text(
                text = when (status) {
                    VerificationStatus.PENDING_ANALYSIS -> "Recebemos seus documentos, dados da bicicleta e reconhecimento facial. O acesso às entregas será liberado após a aprovação do seu cadastro."
                    VerificationStatus.APPROVED -> "Seus documentos e reconhecimento facial foram verificados com sucesso. Agora você já pode ficar online e fazer entregas."
                    VerificationStatus.REJECTED -> "Motivo: ${account?.rejectionReason ?: "Documentos não aprovados."} O CPF ficará retido por 90 dias."
                },
                style = giroTextStyle(15f, FontWeight.Normal, GiroColors.TextSecondary).copy(lineHeight = 21.sp),
                modifier = Modifier.padding(bottom = 24.dp)
            )

            ChecklistRow(
                iconRes = R.drawable.illo_user,
                title = "Dados e bicicleta",
                subtitle = "${account?.name ?: "Ciclista"} · ${account?.bikeType ?: "Bicicleta"}"
            )
            ChecklistRow(
                iconRes = R.drawable.illo_camera,
                title = "Reconhecimento facial e foto da bike",
                subtitle = "Imagens capturadas ao vivo pela câmera"
            )
            ChecklistRow(
                iconRes = R.drawable.illo_shield,
                title = when (status) {
                    VerificationStatus.PENDING_ANALYSIS -> "Aguardando verificação"
                    VerificationStatus.APPROVED -> "Documentos aprovados"
                    VerificationStatus.REJECTED -> "CPF retido por 90 dias"
                },
                subtitle = when (status) {
                    VerificationStatus.PENDING_ANALYSIS -> "Você poderá acessar o mapa assim que o cadastro for aprovado"
                    VerificationStatus.APPROVED -> "Conta liberada para entregas de bike"
                    VerificationStatus.REJECTED -> "Novo cadastro liberado somente após 90 dias"
                },
                highlight = when (status) {
                    VerificationStatus.APPROVED -> GiroColors.Accent
                    VerificationStatus.REJECTED -> GiroColors.Danger
                    VerificationStatus.PENDING_ANALYSIS -> null
                }
            )
        }

        Column(
            modifier = Modifier.padding(top = 10.dp, bottom = 14.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            when (status) {
                VerificationStatus.APPROVED -> {
                    GiroPrimaryButton(title = "Continuar para o app") {
                        vm.proceedAfterApproval()
                    }
                }
                VerificationStatus.PENDING_ANALYSIS -> {
                    GiroPrimaryButton(
                        title = if (vm.isCheckingStatus) "Verificando..." else "Atualizar status",
                        trailingIcon = Icons.Rounded.Refresh,
                        enabled = !vm.isCheckingStatus
                    ) {
                        scope.launch { vm.refreshVerificationStatus() }
                    }
                }
                VerificationStatus.REJECTED -> {
                    GiroSecondaryButton(title = "Entrar com outra conta") {
                        vm.logout()
                    }
                }
            }

            if (status != VerificationStatus.REJECTED) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(44.dp)
                        .clickable { vm.logout() },
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        "Entrar com outra conta",
                        style = giroTextStyle(14.5f, FontWeight.SemiBold, GiroColors.TextSecondary)
                    )
                }
            }
        }
    }
}

@Composable
private fun ChecklistRow(
    iconRes: Int,
    title: String,
    subtitle: String,
    highlight: Color? = null
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 15.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Image(painter = painterResource(iconRes), contentDescription = null, modifier = Modifier.size(40.dp))
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = giroTextStyle(15.5f, FontWeight.Bold, highlight ?: GiroColors.TextPrimary))
            Text(subtitle, style = giroTextStyle(13f, FontWeight.Normal, GiroColors.TextSecondary))
        }
    }
    HorizontalDivider(color = GiroColors.Hairline)
}

@Composable
private fun LocationPermissionScreen(vm: GiroAppViewModel, isNewAccount: Boolean) {
    val isStore = (vm.authenticatedAccount?.role ?: vm.selectedRole) == AccountRole.STORE
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        vm.permissions.markLocationPermissionAsked()
        if (vm.permissions.hasAskedNotificationPermission) {
            vm.enterAppHome()
        } else {
            vm.go(AuthRoute.PermissionNotifications(isNewAccount))
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 24.dp),
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        GiroBackButton(onClick = { vm.goBack() }, modifier = Modifier.padding(top = 8.dp))

        Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Image(painter = painterResource(R.drawable.illo_pin), contentDescription = null, modifier = Modifier.size(112.dp))
            Text(
                if (isStore) "Localização da sua loja" else "Ative sua localização",
                style = giroTextStyle(28f, FontWeight.ExtraBold, GiroColors.TextPrimary, (-0.6).sp)
            )
            Text(
                if (isStore) "Usamos a localização para posicionar seu comércio no mapa e chamar o ciclista mais próximo para retirar."
                else "Usamos seu GPS para encontrar entregas perto de você e guiar sua rota nas ruas em tempo real.",
                style = giroTextStyle(15f, FontWeight.Normal, GiroColors.TextSecondary).copy(lineHeight = 21.sp)
            )
        }

        Column(modifier = Modifier.padding(bottom = 14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            GiroPrimaryButton(title = "Permitir localização", trailingIcon = null) {
                launcher.launch(
                    arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
                )
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(44.dp)
                    .clickable {
                        vm.permissions.markLocationPermissionAsked()
                        if (vm.permissions.hasAskedNotificationPermission) vm.enterAppHome()
                        else vm.go(AuthRoute.PermissionNotifications(isNewAccount))
                    },
                contentAlignment = Alignment.Center
            ) {
                Text("Agora não", style = giroTextStyle(15f, FontWeight.SemiBold, GiroColors.TextSecondary))
            }
        }
    }
}

@Composable
private fun NotificationPermissionScreen(vm: GiroAppViewModel) {
    val isStore = (vm.authenticatedAccount?.role ?: vm.selectedRole) == AccountRole.STORE
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        vm.permissions.markNotificationPermissionAsked()
        vm.enterAppHome()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(GiroColors.Background)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 24.dp),
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        GiroBackButton(onClick = { vm.goBack() }, modifier = Modifier.padding(top = 8.dp))

        Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Image(painter = painterResource(R.drawable.illo_bell), contentDescription = null, modifier = Modifier.size(112.dp))
            Text(
                "Ative as notificações",
                style = giroTextStyle(28f, FontWeight.ExtraBold, GiroColors.TextPrimary, (-0.6).sp)
            )
            Text(
                if (isStore) "Saiba na hora quando o ciclista aceitar a corrida, chegar na sua loja e concluir a entrega."
                else "Receba alertas na hora quando uma loja chamar uma entrega próxima para você aceitar.",
                style = giroTextStyle(15f, FontWeight.Normal, GiroColors.TextSecondary).copy(lineHeight = 21.sp)
            )
        }

        Column(modifier = Modifier.padding(bottom = 14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            GiroPrimaryButton(title = "Ativar notificações", trailingIcon = null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    launcher.launch(Manifest.permission.POST_NOTIFICATIONS)
                } else {
                    vm.permissions.markNotificationPermissionAsked()
                    vm.enterAppHome()
                }
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(44.dp)
                    .clickable {
                        vm.permissions.markNotificationPermissionAsked()
                        vm.enterAppHome()
                    },
                contentAlignment = Alignment.Center
            ) {
                Text("Agora não", style = giroTextStyle(15f, FontWeight.SemiBold, GiroColors.TextSecondary))
            }
        }
    }
}
