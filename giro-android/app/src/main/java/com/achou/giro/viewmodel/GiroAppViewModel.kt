package com.achou.giro.viewmodel

import android.app.Application
import android.content.Context
import android.graphics.Bitmap
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.achou.giro.audio.GiroVoiceNavigator
import com.achou.giro.data.GiroBackendService
import com.achou.giro.data.PermissionsAndLocationManager
import com.achou.giro.model.AccountRole
import com.achou.giro.model.AuthRoute
import com.achou.giro.model.BikeColorOption
import com.achou.giro.model.BikeType
import com.achou.giro.model.DriverRideRecord
import com.achou.giro.model.DriverRideStatus
import com.achou.giro.model.LocalAccount
import com.achou.giro.model.RegisterResult
import com.achou.giro.model.RideOffer
import com.achou.giro.model.StoreDeliveryPhase
import com.achou.giro.model.StoreDeliveryRecord
import com.achou.giro.model.StoreDeliveryStatus
import com.achou.giro.model.VerificationStatus
import com.achou.giro.service.GiroDriverService
import com.achou.giro.ui.components.bitmapToJpegBase64
import com.achou.giro.ui.theme.formatCurrencyBr
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

class GiroAppViewModel(application: Application) : AndroidViewModel(application) {
    private val prefs = application.getSharedPreferences("giro_android_prefs_v1", Context.MODE_PRIVATE)
    private val accountsKey = "giro_android_accounts_v1"
    private val activeSessionKey = "giro_active_session_contact_v1"
    private val storeDeliveriesKey = "giro_store_deliveries_v1"
    private val mapboxTokenKey = "giro_cached_mapbox_token_v1"

    val permissions = PermissionsAndLocationManager(application)
    val voiceNavigator = GiroVoiceNavigator(application)

    var mapboxToken by mutableStateOf(prefs.getString(mapboxTokenKey, "").orEmpty())
    var route by mutableStateOf<AuthRoute>(AuthRoute.Welcome)
    var errorMessage by mutableStateOf<String?>(null)
    var authenticatedAccount by mutableStateOf<LocalAccount?>(null)
    var selectedRole by mutableStateOf(AccountRole.CYCLIST)

    // Login state
    var loginContact by mutableStateOf("")
    var loginPassword by mutableStateOf("")

    // Register state
    var storeName by mutableStateOf("")
    var fullName by mutableStateOf("")
    var document by mutableStateOf("")
    var bikeType by mutableStateOf("")
    var bikeColor by mutableStateOf("")
    var bikePhoto by mutableStateOf<Bitmap?>(null)
    var facialPhoto by mutableStateOf<Bitmap?>(null)
    var storeAddress by mutableStateOf("")
    var registerContact by mutableStateOf("")
    var registerPassword by mutableStateOf("")
    var isSubmittingRegistration by mutableStateOf(false)
    var isValidatingStep by mutableStateOf(false)
    var isCheckingStatus by mutableStateOf(false)

    // Driver home & real-time dispatch state
    var isDriverOnline by mutableStateOf(false)
    var incomingOffer by mutableStateOf<RideOffer?>(null)
    var activeRide by mutableStateOf<RideOffer?>(null)
    var rideStage by mutableStateOf("accepted")
    var confirmationCodeInput by mutableStateOf("")
    var rideError by mutableStateOf<String?>(null)
    var isProcessingRideAction by mutableStateOf(false)
    var driverTodayEarnings by mutableDoubleStateOf(12.0)
    var driverRides by mutableStateOf(sampleDriverRides())
    var isAppInForeground by mutableStateOf(true)
    private var driverPollJob: Job? = null

    // Store home state
    var storePhase by mutableStateOf(StoreDeliveryPhase.IDLE)
    var storeDeliveries by mutableStateOf(StoreDeliveryRecord.decodeList(prefs.getString(storeDeliveriesKey, null)))
    var clientName by mutableStateOf("")
    var clientWhatsapp by mutableStateOf("")
    var dropoffAddress by mutableStateOf("")
    var paymentMethod by mutableStateOf("Pix")
    var activeStoreDelivery by mutableStateOf<StoreDeliveryRecord?>(null)
    var activeStoreDeliveryId by mutableStateOf<String?>(null)
    var acceptedDriverBikeModel by mutableStateOf("Bicicleta urbana")
    var acceptedDriverRating by mutableStateOf("4,9")
    var remainingMetersToStore by mutableIntStateOf(350)
    var didRateActiveRider by mutableStateOf(false)
    var storeError by mutableStateOf<String?>(null)
    private var storeLifecycleJob: Job? = null

    init {
        restoreSavedSession()
        viewModelScope.launch {
            repeat(5) {
                val token = GiroBackendService.fetchPublicMapboxToken()
                if (!token.isNullOrBlank()) {
                    mapboxToken = token
                    prefs.edit().putString(mapboxTokenKey, token).apply()
                    return@launch
                }
                delay(1500L)
            }
        }
    }

    private fun restoreSavedSession() {
        val contact = prefs.getString(activeSessionKey, null)?.trim() ?: return
        val saved = loadAccounts().firstOrNull { it.contact.equals(contact, ignoreCase = true) } ?: return
        authenticatedAccount = saved
        selectedRole = saved.role
        route = if (saved.role == AccountRole.CYCLIST && saved.verificationStatus != VerificationStatus.APPROVED) {
            AuthRoute.AnalysisPending
        } else {
            resolvedPostAuthRoute(saved, isNewAccount = false)
        }
        viewModelScope.launch { refreshVerificationStatus() }
    }

    private fun resolvedPostAuthRoute(account: LocalAccount, isNewAccount: Boolean): AuthRoute {
        if (!permissions.hasAskedLocationPermission) {
            return AuthRoute.PermissionLocation(isNewAccount)
        }
        if (!permissions.hasAskedNotificationPermission) {
            return AuthRoute.PermissionNotifications(isNewAccount)
        }
        return if (account.role == AccountRole.STORE) AuthRoute.StoreHome else AuthRoute.DriverHome
    }

    fun go(next: AuthRoute) {
        errorMessage = null
        route = next
    }

    fun startLogin() {
        loginContact = ""
        loginPassword = ""
        go(AuthRoute.LoginContact)
    }

    fun startRegister() {
        storeName = ""
        fullName = ""
        document = ""
        bikeType = ""
        bikeColor = ""
        bikePhoto = null
        facialPhoto = null
        storeAddress = ""
        registerContact = ""
        registerPassword = ""
        isSubmittingRegistration = false
        go(AuthRoute.RegisterRole)
    }

    fun chooseRole(role: AccountRole) {
        selectedRole = role
        go(if (role == AccountRole.STORE) AuthRoute.RegisterStoreName else AuthRoute.RegisterName)
    }

    fun goBack() {
        when (route) {
            AuthRoute.LoginContact, AuthRoute.RegisterRole -> go(AuthRoute.Welcome)
            AuthRoute.LoginPassword -> go(AuthRoute.LoginContact)
            AuthRoute.RegisterStoreName -> go(AuthRoute.RegisterRole)
            AuthRoute.RegisterName -> go(if (selectedRole == AccountRole.STORE) AuthRoute.RegisterStoreName else AuthRoute.RegisterRole)
            AuthRoute.RegisterDocument -> go(AuthRoute.RegisterName)
            AuthRoute.RegisterBikeType -> go(AuthRoute.RegisterDocument)
            AuthRoute.RegisterBikeColor -> go(AuthRoute.RegisterBikeType)
            AuthRoute.RegisterBikePhoto -> go(AuthRoute.RegisterBikeColor)
            AuthRoute.RegisterFacialPhoto -> go(AuthRoute.RegisterBikePhoto)
            AuthRoute.RegisterStoreAddress -> go(AuthRoute.RegisterDocument)
            AuthRoute.RegisterContact -> go(if (selectedRole == AccountRole.STORE) AuthRoute.RegisterStoreAddress else AuthRoute.RegisterFacialPhoto)
            AuthRoute.RegisterPassword -> go(AuthRoute.RegisterContact)
            AuthRoute.AnalysisPending -> logout()
            is AuthRoute.PermissionLocation -> {
                val isNew = (route as AuthRoute.PermissionLocation).isNewAccount
                if (isNew) go(if (selectedRole == AccountRole.STORE) AuthRoute.RegisterPassword else AuthRoute.AnalysisPending)
                else go(AuthRoute.LoginPassword)
            }
            is AuthRoute.PermissionNotifications -> {
                val isNew = (route as AuthRoute.PermissionNotifications).isNewAccount
                go(AuthRoute.PermissionLocation(isNew))
            }
            AuthRoute.StoreHome, AuthRoute.DriverHome, AuthRoute.Welcome -> Unit
        }
    }

    fun submitLoginContact() {
        val cleaned = loginContact.trim()
        if (cleaned.length < 4) {
            errorMessage = "Informe seu e-mail ou telefone."
            return
        }
        loginContact = cleaned
        go(AuthRoute.LoginPassword)
    }

    fun submitLoginPassword() {
        if (loginPassword.isBlank()) {
            errorMessage = "Digite sua senha para entrar."
            return
        }
        val normalized = loginContact.lowercase()
        val match = loadAccounts().firstOrNull {
            it.contact.equals(normalized, ignoreCase = true) && it.password == loginPassword
        }
        if (match != null) {
            authenticatedAccount = match
            prefs.edit().putString(activeSessionKey, match.contact.lowercase()).apply()
            if (match.role == AccountRole.CYCLIST && match.verificationStatus != VerificationStatus.APPROVED) {
                go(AuthRoute.AnalysisPending)
                viewModelScope.launch { refreshVerificationStatus() }
            } else {
                go(resolvedPostAuthRoute(match, isNewAccount = false))
            }
            return
        }

        viewModelScope.launch {
            val dto = GiroBackendService.loginAccount(loginContact, loginPassword)
            if (dto == null) {
                errorMessage = "E-mail/telefone ou senha incorretos."
                return@launch
            }
            val role = AccountRole.fromRaw(dto.role)
            val status = VerificationStatus.fromRaw(dto.verificationStatus)
            val account = LocalAccount(
                id = UUID.randomUUID().toString(),
                role = role,
                name = dto.fullName ?: "Ciclista GIRO",
                storeName = dto.storeName,
                document = dto.cpf.orEmpty(),
                storeAddress = dto.storeAddress,
                contact = dto.contact ?: dto.email ?: loginContact,
                password = loginPassword,
                bikeType = dto.bikeType,
                bikeColor = dto.bikeColor,
                verificationStatus = status,
                rejectionReason = dto.rejectionReason,
                blockedUntilIso = dto.blockedUntil,
                backendUserId = dto.id
            )
            persistAccount(account)
            if (role == AccountRole.CYCLIST && status != VerificationStatus.APPROVED) {
                go(AuthRoute.AnalysisPending)
            } else {
                go(resolvedPostAuthRoute(account, isNewAccount = false))
            }
        }
    }

    fun submitStoreName() {
        val clean = storeName.trim()
        if (clean.length < 2) {
            errorMessage = "Informe o nome da sua loja ou comércio."
            return
        }
        storeName = clean
        go(AuthRoute.RegisterName)
    }

    fun submitName() {
        val clean = fullName.trim()
        if (clean.length < 2) {
            errorMessage = "Digite seu nome completo."
            return
        }
        fullName = clean
        go(AuthRoute.RegisterDocument)
    }

    fun formatDocumentInput(raw: String) {
        val maxLen = if (selectedRole == AccountRole.STORE) 14 else 11
        document = raw.filter { it.isDigit() }.take(maxLen)
    }

    fun submitDocument() {
        if (isValidatingStep) return
        val digits = document.filter { it.isDigit() }
        if (selectedRole == AccountRole.CYCLIST && !isValidCpf(digits)) {
            errorMessage = "Digite um CPF válido para continuar."
            return
        }
        if (selectedRole == AccountRole.STORE && digits.length != 11 && digits.length != 14) {
            errorMessage = "Informe um CPF (11 dígitos) ou CNPJ (14 dígitos) válido."
            return
        }
        isValidatingStep = true
        errorMessage = null
        viewModelScope.launch {
            val (ok, err) = GiroBackendService.validateField("document", digits, selectedRole.raw)
            isValidatingStep = false
            if (!ok) {
                errorMessage = err
                return@launch
            }
            go(if (selectedRole == AccountRole.STORE) AuthRoute.RegisterStoreAddress else AuthRoute.RegisterBikeType)
        }
    }

    fun chooseBikeType(type: BikeType) {
        bikeType = type.label
        go(AuthRoute.RegisterBikeColor)
    }

    fun chooseBikeColor(option: BikeColorOption) {
        bikeColor = option.name
        go(AuthRoute.RegisterBikePhoto)
    }

    fun submitBikePhoto() {
        if (bikePhoto == null || (bikePhoto?.width ?: 0) <= 2) {
            errorMessage = "Capture uma foto da bicicleta antes de continuar."
            return
        }
        go(AuthRoute.RegisterFacialPhoto)
    }

    fun submitFacialPhoto() {
        if (facialPhoto == null || (facialPhoto?.width ?: 0) <= 2) {
            errorMessage = "Realize a captura facial antes de continuar."
            return
        }
        go(AuthRoute.RegisterContact)
    }

    fun submitStoreAddress() {
        val clean = storeAddress.trim()
        if (clean.length < 5) {
            errorMessage = "Informe o endereço completo da loja."
            return
        }
        storeAddress = clean
        go(AuthRoute.RegisterContact)
    }

    fun submitRegisterContact() {
        if (isValidatingStep) return
        val clean = registerContact.trim()
        val emailOk = clean.contains("@") && clean.contains(".")
        val digits = clean.filter { it.isDigit() }
        if (!emailOk && digits.length < 10) {
            errorMessage = "Informe um e-mail válido ou WhatsApp com DDD."
            return
        }
        registerContact = clean
        isValidatingStep = true
        errorMessage = null
        viewModelScope.launch {
            val (ok, err) = GiroBackendService.validateField("contact", clean, selectedRole.raw)
            isValidatingStep = false
            if (!ok) {
                errorMessage = err
                return@launch
            }
            go(AuthRoute.RegisterPassword)
        }
    }

    fun submitRegisterPassword() {
        if (registerPassword.length < 8) {
            errorMessage = "A senha deve ter pelo menos 8 caracteres."
            return
        }
        if (isSubmittingRegistration) return
        isSubmittingRegistration = true
        errorMessage = null

        val bikeB64 = bikePhoto?.takeIf { it.width > 2 }?.let { bitmapToJpegBase64(it) }
        val faceB64 = facialPhoto?.takeIf { it.width > 2 }?.let { bitmapToJpegBase64(it) }

        val draft = LocalAccount(
            id = UUID.randomUUID().toString(),
            role = selectedRole,
            name = fullName,
            storeName = if (selectedRole == AccountRole.STORE) storeName else null,
            document = document,
            storeAddress = if (selectedRole == AccountRole.STORE) storeAddress else null,
            contact = registerContact,
            password = registerPassword,
            bikeType = if (selectedRole == AccountRole.CYCLIST) bikeType else null,
            bikeColor = if (selectedRole == AccountRole.CYCLIST) bikeColor else null,
            verificationStatus = if (selectedRole == AccountRole.CYCLIST) VerificationStatus.PENDING_ANALYSIS else VerificationStatus.APPROVED,
            bikePhotoBase64 = bikeB64,
            facialPhotoBase64 = faceB64
        )

        viewModelScope.launch {
            val result = GiroBackendService.registerAccount(draft)
            isSubmittingRegistration = false
            var finalAccount = draft
            when (result) {
                is RegisterResult.Rejected -> {
                    errorMessage = result.message
                    return@launch
                }
                is RegisterResult.Synced -> {
                    finalAccount = finalAccount.copy(
                        backendUserId = result.user.id,
                        verificationStatus = VerificationStatus.fromRaw(result.user.verificationStatus),
                        bikePhotoBase64 = null,
                        facialPhotoBase64 = null
                    )
                }
                RegisterResult.Offline -> {
                    errorMessage = "Sem conexão com o servidor. Confira se o Docker está ativo e tente novamente."
                    return@launch
                }
            }
            persistAccount(finalAccount)
            if (selectedRole == AccountRole.CYCLIST) {
                go(AuthRoute.AnalysisPending)
            } else {
                go(resolvedPostAuthRoute(finalAccount, isNewAccount = true))
            }
        }
    }

    suspend fun refreshVerificationStatus() {
        val acc = authenticatedAccount ?: return
        isCheckingStatus = true
        val dto = GiroBackendService.fetchVerificationStatus(acc.backendUserId, acc.contact)
        isCheckingStatus = false
        if (dto != null) {
            val updated = acc.copy(
                backendUserId = dto.id,
                verificationStatus = VerificationStatus.fromRaw(dto.verificationStatus),
                rejectionReason = dto.rejectionReason,
                blockedUntilIso = dto.blockedUntil
            )
            persistAccount(updated)
        }
    }

    fun proceedAfterApproval() {
        val acc = authenticatedAccount ?: return
        if (acc.verificationStatus != VerificationStatus.APPROVED) return
        go(resolvedPostAuthRoute(acc, isNewAccount = true))
    }

    fun enterAppHome() {
        val acc = authenticatedAccount ?: return
        if (acc.role == AccountRole.CYCLIST && acc.verificationStatus != VerificationStatus.APPROVED) {
            go(AuthRoute.AnalysisPending)
            return
        }
        go(if (acc.role == AccountRole.STORE) AuthRoute.StoreHome else AuthRoute.DriverHome)
    }

    fun logout() {
        setDriverOnlineState(false)
        prefs.edit().remove(activeSessionKey).apply()
        authenticatedAccount = null
        go(AuthRoute.Welcome)
    }

    fun updateProfileNames(name: String, storeNameInput: String? = null, storeAddrInput: String? = null, bikeInput: String? = null) {
        val acc = authenticatedAccount ?: return
        val updated = acc.copy(
            name = name.ifBlank { acc.name },
            storeName = storeNameInput?.ifBlank { acc.storeName } ?: acc.storeName,
            storeAddress = storeAddrInput?.ifBlank { acc.storeAddress } ?: acc.storeAddress,
            bikeType = bikeInput?.ifBlank { acc.bikeType } ?: acc.bikeType
        )
        persistAccount(updated)
    }

    fun updatePassword(current: String, next: String): String? {
        val acc = authenticatedAccount ?: return "Sessão inválida."
        if (current != acc.password) return "A senha atual está incorreta."
        if (next.length < 8) return "A nova senha precisa ter pelo menos 8 caracteres."
        persistAccount(acc.copy(password = next))
        return null
    }

    fun deleteAccount() {
        val acc = authenticatedAccount
        if (acc != null) {
            val remaining = loadAccounts().filterNot { it.contact.equals(acc.contact, ignoreCase = true) }
            saveAccounts(remaining)
        }
        logout()
    }

    // MARK: - Driver Real-Time Dispatch

    val driverDispatchId: String
        get() = authenticatedAccount?.backendUserId?.toString()
            ?: authenticatedAccount?.contact?.lowercase()?.let { "android-$it" }
            ?: "android-driver"

    fun setDriverOnlineState(online: Boolean) {
        isDriverOnline = online
        if (online) {
            permissions.startDriverTracking()
            GiroDriverService.start(getApplication())
            startDriverPolling()
        } else {
            permissions.stopDriverTracking()
            GiroDriverService.stop(getApplication())
            driverPollJob?.cancel()
            driverPollJob = null
            incomingOffer = null
            voiceNavigator.stopRideAlertSound()
            voiceNavigator.stopSpeaking()
            viewModelScope.launch { GiroBackendService.setDriverOffline(driverDispatchId) }
        }
    }

    private fun startDriverPolling() {
        driverPollJob?.cancel()
        rideError = null
        val acc = authenticatedAccount
        val name = acc?.name ?: "Ciclista GIRO"
        val bike = listOfNotNull(acc?.bikeType, acc?.bikeColor).filter { it.isNotBlank() }.joinToString(" • ").ifBlank { "Bicicleta urbana" }

        driverPollJob = viewModelScope.launch {
            var tick = 0
            while (isActive && isDriverOnline) {
                val point = permissions.userCoordinate.value
                val lat = point?.lat ?: -6.0462
                val lng = point?.lng ?: -38.4586

                if (tick % 8 == 0) {
                    GiroBackendService.setDriverOnline(driverDispatchId, name, bike, lat, lng)
                }

                if (activeRide == null) {
                    val offer = GiroBackendService.pollRideOffer(driverDispatchId, point?.lat, point?.lng)
                    if (offer != null && incomingOffer?.deliveryId != offer.deliveryId) {
                        incomingOffer = offer
                        if (!isAppInForeground) {
                            permissions.showIncomingRideNotification(
                                storeName = offer.storeName,
                                fareText = formatCurrencyBr(offer.value),
                                kmText = "${String.format(Locale("pt", "BR"), "%.1f", offer.km)} km"
                            )
                        }
                        voiceNavigator.startRideAlertSound()
                        voiceNavigator.speak("Nova corrida de ${offer.storeName}. Valor ${formatCurrencyBr(offer.value)}.")
                    } else if (offer == null && incomingOffer != null) {
                        incomingOffer = null
                        voiceNavigator.stopRideAlertSound()
                        voiceNavigator.stopSpeaking()
                    }
                }
                tick += 1
                delay(2000L)
            }
        }
    }

    fun acceptIncomingOffer(offer: RideOffer) {
        if (isProcessingRideAction) return
        isProcessingRideAction = true
        rideError = null
        voiceNavigator.stopRideAlertSound()
        voiceNavigator.stopSpeaking()

        viewModelScope.launch {
            val accepted = GiroBackendService.acceptRideOffer(driverDispatchId, offer.deliveryId)
            isProcessingRideAction = false
            if (accepted) {
                incomingOffer = null
                activeRide = offer
                rideStage = "accepted"
                confirmationCodeInput = ""
                voiceNavigator.speak("Corrida aceita. Siga para retirada em ${offer.pickupAddr}.")
            } else {
                incomingOffer = null
                rideError = "Corrida não está mais disponível."
            }
        }
    }

    fun declineIncomingOffer(offer: RideOffer) {
        voiceNavigator.stopRideAlertSound()
        voiceNavigator.stopSpeaking()
        incomingOffer = null
        viewModelScope.launch {
            GiroBackendService.declineRideOffer(driverDispatchId, offer.deliveryId)
        }
    }

    fun advanceActiveRide(nextStage: String, code: String? = null) {
        val ride = activeRide ?: return
        if (isProcessingRideAction) return
        isProcessingRideAction = true
        rideError = null

        viewModelScope.launch {
            val err = GiroBackendService.updateDeliveryStage(ride.deliveryId, nextStage, code)
            isProcessingRideAction = false
            if (err != null) {
                rideError = err
                return@launch
            }
            when (nextStage) {
                "arrived" -> {
                    rideStage = "arrived"
                    voiceNavigator.speak("Chegada confirmada na loja.")
                }
                "started" -> {
                    rideStage = "started"
                    voiceNavigator.speak("Entrega iniciada. Siga até ${ride.dropoffAddr}.")
                }
                "completed" -> {
                    driverTodayEarnings += ride.value
                    driverRides = listOf(
                        DriverRideRecord(
                            id = ride.deliveryId,
                            code = ride.code ?: "----",
                            storeName = ride.storeName,
                            pickupAddress = ride.pickupAddr,
                            clientName = ride.clientName,
                            dropoffAddress = ride.dropoffAddr,
                            distanceKm = ride.km,
                            value = ride.value,
                            payment = ride.payment,
                            dateText = "Hoje · ${SimpleDateFormat("HH:mm", Locale("pt", "BR")).format(Date())}",
                            status = DriverRideStatus.COMPLETED
                        )
                    ) + driverRides
                    activeRide = null
                    rideStage = "accepted"
                    confirmationCodeInput = ""
                    voiceNavigator.speak("Entrega finalizada. Você ganhou ${formatCurrencyBr(ride.value)}.")
                }
            }
        }
    }

    // MARK: - Store Delivery Flow

    fun callCyclist() {
        val cleanClient = clientName.trim()
        val cleanAddr = dropoffAddress.trim()
        if (cleanClient.isEmpty() || cleanAddr.isEmpty()) return

        storeLifecycleJob?.cancel()
        storeError = null
        val acc = authenticatedAccount
        val storeLabel = acc?.storeName ?: "Loja GIRO"
        val pickupAddr = acc?.storeAddress ?: "Endereço da loja"
        val phone = clientWhatsapp.filter { it.isDigit() }
        val point = permissions.userCoordinate.value
        val lat = point?.lat ?: -6.0462
        val lng = point?.lng ?: -38.4586

        storePhase = StoreDeliveryPhase.SEARCHING
        didRateActiveRider = false
        remainingMetersToStore = 350
        voiceNavigator.speak("Procurando ciclista próximo da loja.")

        storeLifecycleJob = viewModelScope.launch {
            val created = GiroBackendService.createStoreDelivery(
                storeName = storeLabel,
                pickupAddr = pickupAddr,
                clientName = cleanClient,
                clientWhatsapp = phone,
                dropoffAddr = cleanAddr,
                payment = paymentMethod,
                lat = lat,
                lng = lng
            )
            if (created == null) {
                storeError = "Não foi possível enviar o pedido ao servidor."
                storePhase = StoreDeliveryPhase.COMPOSING
                return@launch
            }

            activeStoreDeliveryId = created.deliveryId
            val timeText = SimpleDateFormat("HH:mm", Locale("pt", "BR")).format(Date())
            val draftRecord = StoreDeliveryRecord(
                id = created.deliveryId,
                code = created.code,
                clientName = cleanClient,
                clientWhatsapp = phone,
                address = cleanAddr,
                payment = paymentMethod,
                value = 6.00,
                distanceKm = 1.3,
                riderName = "Ciclista GIRO",
                dateText = "Hoje · $timeText",
                status = StoreDeliveryStatus.EM_ROTA
            )
            activeStoreDelivery = draftRecord

            while (isActive && storePhase != StoreDeliveryPhase.IDLE && storePhase != StoreDeliveryPhase.DELIVERED) {
                delay(2000L)
                val remote = GiroBackendService.pollStoreDelivery(created.deliveryId) ?: continue
                val riderName = remote.driverName ?: activeStoreDelivery?.riderName ?: "Ciclista GIRO"
                remote.driverBikeModel?.let { acceptedDriverBikeModel = it }
                remote.driverRating?.let { acceptedDriverRating = it }

                when (remote.status) {
                    "accepted" -> {
                        if (storePhase == StoreDeliveryPhase.SEARCHING) {
                            val acceptedRecord = (activeStoreDelivery ?: draftRecord).copy(riderName = riderName)
                            activeStoreDelivery = acceptedRecord
                            if (storeDeliveries.none { it.id == acceptedRecord.id }) {
                                storeDeliveries = listOf(acceptedRecord) + storeDeliveries
                                saveStoreDeliveries()
                            }
                            storePhase = StoreDeliveryPhase.COMING_TO_STORE
                            voiceNavigator.speak("Ciclista encontrado! $riderName está indo até sua loja.")
                        }
                    }
                    "arrived" -> {
                        if (storePhase != StoreDeliveryPhase.ARRIVED_AT_STORE) {
                            storePhase = StoreDeliveryPhase.ARRIVED_AT_STORE
                            voiceNavigator.speak("Seu ciclista acabou de chegar na porta da loja.")
                        }
                    }
                    "out_for_delivery" -> {
                        if (storePhase != StoreDeliveryPhase.OUT_FOR_DELIVERY) {
                            storePhase = StoreDeliveryPhase.OUT_FOR_DELIVERY
                            voiceNavigator.speak("Ciclista saiu para entrega.")
                        }
                    }
                    "delivered" -> {
                        completeStoreDeliveryLocally()
                        break
                    }
                    "cancelled" -> {
                        activeStoreDelivery = null
                        activeStoreDeliveryId = null
                        storePhase = StoreDeliveryPhase.IDLE
                        break
                    }
                }
            }
        }
    }

    fun cancelStoreSearch() {
        storeLifecycleJob?.cancel()
        val id = activeStoreDeliveryId
        activeStoreDelivery = null
        activeStoreDeliveryId = null
        storePhase = StoreDeliveryPhase.IDLE
        if (id != null) {
            viewModelScope.launch { GiroBackendService.cancelStoreDelivery(id) }
        }
    }

    fun confirmRiderArrivedAtStore() {
        storePhase = StoreDeliveryPhase.ARRIVED_AT_STORE
        voiceNavigator.speak("Seu ciclista acabou de chegar na porta da loja.")
        val id = activeStoreDeliveryId ?: return
        viewModelScope.launch { GiroBackendService.updateDeliveryStage(id, "arrived") }
    }

    fun startStoreDeliveryToCustomer() {
        storePhase = StoreDeliveryPhase.OUT_FOR_DELIVERY
        voiceNavigator.speak("Ciclista saiu para entrega.")
        val id = activeStoreDeliveryId ?: return
        viewModelScope.launch { GiroBackendService.updateDeliveryStage(id, "started") }
    }

    fun completeStoreDelivery() {
        val id = activeStoreDeliveryId
        val code = activeStoreDelivery?.code
        if (id != null && code != null) {
            viewModelScope.launch { GiroBackendService.updateDeliveryStage(id, "completed", code) }
        }
        completeStoreDeliveryLocally()
    }

    private fun completeStoreDeliveryLocally() {
        val active = activeStoreDelivery ?: return
        if (storePhase != StoreDeliveryPhase.DELIVERED) {
            storeDeliveries = storeDeliveries.map {
                if (it.id == active.id) it.copy(status = StoreDeliveryStatus.ENTREGUE) else it
            }
            saveStoreDeliveries()
            storePhase = StoreDeliveryPhase.DELIVERED
            voiceNavigator.speak("Entrega concluída!")
        }
    }

    fun resetStoreToIdle() {
        storeLifecycleJob?.cancel()
        activeStoreDelivery = null
        activeStoreDeliveryId = null
        clientName = ""
        clientWhatsapp = ""
        dropoffAddress = ""
        storeError = null
        storePhase = StoreDeliveryPhase.IDLE
    }

    // MARK: - Persistence & Validation Helpers

    private fun persistAccount(account: LocalAccount) {
        authenticatedAccount = account
        prefs.edit().putString(activeSessionKey, account.contact.lowercase()).apply()
        val list = loadAccounts().toMutableList()
        val idx = list.indexOfFirst { it.contact.equals(account.contact, ignoreCase = true) }
        if (idx >= 0) list[idx] = account else list.add(0, account)
        saveAccounts(list)
    }

    private fun loadAccounts(): List<LocalAccount> {
        val raw = prefs.getString(accountsKey, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { LocalAccount.fromJson(arr.getJSONObject(it)) }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun saveAccounts(list: List<LocalAccount>) {
        val arr = JSONArray()
        list.forEach { arr.put(it.toJson()) }
        prefs.edit().putString(accountsKey, arr.toString()).apply()
    }

    private fun saveStoreDeliveries() {
        prefs.edit().putString(storeDeliveriesKey, StoreDeliveryRecord.encodeList(storeDeliveries)).apply()
    }

    private fun isValidCpf(digits: String): Boolean {
        if (digits.length != 11 || digits.all { it == digits[0] }) return false
        val nums = digits.map { it.digitToInt() }
        val d1 = ((0..8).sumOf { nums[it] * (10 - it) } * 10) % 11 % 10
        val d2 = ((0..9).sumOf { nums[it] * (11 - it) } * 10) % 11 % 10
        return d1 == nums[9] && d2 == nums[10]
    }

    val registerProgress: Float?
        get() = when (route) {
            AuthRoute.RegisterRole -> if (selectedRole == AccountRole.STORE) 0.14f else 0.11f
            AuthRoute.RegisterStoreName -> 0.28f
            AuthRoute.RegisterName -> if (selectedRole == AccountRole.STORE) 0.42f else 0.22f
            AuthRoute.RegisterDocument -> if (selectedRole == AccountRole.STORE) 0.56f else 0.33f
            AuthRoute.RegisterBikeType -> 0.44f
            AuthRoute.RegisterBikeColor -> 0.55f
            AuthRoute.RegisterBikePhoto -> 0.66f
            AuthRoute.RegisterFacialPhoto -> 0.77f
            AuthRoute.RegisterStoreAddress -> 0.70f
            AuthRoute.RegisterContact -> if (selectedRole == AccountRole.STORE) 0.84f else 0.88f
            AuthRoute.RegisterPassword -> 1f
            AuthRoute.LoginContact -> 0.5f
            AuthRoute.LoginPassword -> 1f
            else -> null
        }

    override fun onCleared() {
        driverPollJob?.cancel()
        voiceNavigator.release()
        super.onCleared()
    }

    private fun sampleDriverRides(): List<DriverRideRecord> = listOf(
        DriverRideRecord("1", "4829", "Padaria Central", "Av. Paulista, 1374", "Fernanda Oliveira", "Rua Coronel Porto, 140", 1.2, 5.50, "Pix", "Hoje · 18:15", DriverRideStatus.COMPLETED),
        DriverRideRecord("2", "7314", "Farmácia Vida", "Rua São Vicente, 298", "Camila Rodrigues", "Av. Central, 320", 1.8, 6.50, "Dinheiro", "Hoje · 16:40", DriverRideStatus.COMPLETED),
        DriverRideRecord("3", "9205", "Café da Praça", "Praça da Matriz, 44", "Rafael Mendes", "Rua São Judas Tadeu, 210", 0.9, 0.0, "Pix", "Hoje · 14:10", DriverRideStatus.CANCELLED_BY_USER)
    )
}
