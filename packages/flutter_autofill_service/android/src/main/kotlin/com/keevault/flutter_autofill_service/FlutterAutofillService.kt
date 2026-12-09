package com.keevault.flutter_autofill_service

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.app.assist.AssistStructure
import android.content.ComponentName
import android.content.Intent
import android.content.IntentSender
import android.content.pm.PackageManager
import android.content.res.Resources
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.TransactionTooLargeException
import android.service.autofill.*
import android.service.autofill.FillRequest.FLAG_COMPATIBILITY_MODE_REQUEST
import android.service.autofill.FillRequest.FLAG_MANUAL_REQUEST
import android.service.autofill.FillRequest.FLAG_SUPPORTS_FILL_DIALOG
import android.view.View
import android.view.View.AUTOFILL_TYPE_TEXT
import android.view.autofill.AutofillId
import com.keevault.flutter_autofill_service.SaveHelper.createSaveInfo
import com.squareup.moshi.JsonClass
import com.squareup.moshi.Moshi
import io.github.oshai.kotlinlogging.KotlinLogging
import org.tinylog.Level
import org.tinylog.policies.DynamicPolicy
import java.util.*


private val logger = KotlinLogging.logger {}

class FlutterAutofillService : AutofillService() {

    private val excludedPackages = listOf(
        "com.keevault.keevault",
        "android",
        "com.android.settings",
        "com.oneplus.applocker",
    )

    private lateinit var autofillPreferenceStore: AutofillPreferenceStore
    private var unlockLabel = "Autofill"
    private var unlockDrawableId = R.drawable.ic_lock_24dp

    override fun onCreate() {
        super.onCreate()
        autofillPreferenceStore = AutofillPreferenceStore.getInstance(applicationContext)
        System.setProperty("logs.folder", filesDir.absolutePath + "/logs");
        val provider = org.tinylog.provider.ProviderRegistry.getLoggingProvider() as? DynamicLevelLoggingProvider
        provider?.activeLevel = if (autofillPreferenceStore.autofillPreferences.enableDebug) Level.TRACE else Level.OFF
        logger.debug { "Autofill service was created. debug: ${autofillPreferenceStore.autofillPreferences.enableDebug}" }
    }

    override fun onConnected() {
        super.onConnected()

        // Make sure we have the latest log level configuration each time we are asked to start the autofill procedure.
        // Android may re-use the same process for a long time and we may have had the shared preferences updated from
        // a different process/task in the mean time.
        val provider = org.tinylog.provider.ProviderRegistry.getLoggingProvider() as? DynamicLevelLoggingProvider
        provider?.activeLevel = if (autofillPreferenceStore.autofillPreferences.enableDebug) Level.TRACE else Level.OFF

        // If the user has just deleted the autofill logs through the main app, the file handle
        // already open from this process will remain the active destination for new log entries
        // until something causes it to roll over to a new file. This call to tinylog forces the
        // file to roll at this point, so we will generally have one log file per autofill
        // operation and we'll therefore be unlikely to ever hit the 1MB file size limit,
        // although we enable that too just in case. Thus maximum space taken up by log files
        // (per the config in the example project) is going to be 30MB but in reality it will be
        // much less.
        DynamicPolicy.setReset()

        logger.debug { "onConnected." }
        val self = ComponentName(this, javaClass)

        val metaData = packageManager.getServiceInfo(self, PackageManager.GET_META_DATA).metaData
        metaData.getString("com.keevault.flutter_autofill_service.unlock_label")?.let {
            unlockLabel = it
        }
        metaData.getString("com.keevault.flutter_autofill_service.unlock_drawable_name")?.let {
            unlockDrawableId = getDrawable(it)
        }
        //TODO: Find a way to localise this message and the "pick another" message
        logger.info { "Unlock label will be $unlockLabel" }
    }

    private fun getDrawable(name: String): Int {
        val resources: Resources = resources
        return resources.getIdentifier(
            name, "drawable",
            packageName
        )
    }

    override fun onFillRequest(
        request: FillRequest,
        cancellationSignal: CancellationSignal,
        callback: FillCallback
    ) {
        logger.info { "Got fill request $request" }

        val context = request.fillContexts.last()
        val focusedId = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            context.focusedId
        } else {
            null
        }
        val parser = AssistStructureParser(context.structure, focusedId)

        val autoFillIds = parser.autoFillIds.distinct()
        var useLabel = unlockLabel
        val clientState = Bundle()
        val compatModeRequested = request.flags.hasFlag(FLAG_COMPATIBILITY_MODE_REQUEST)
        val manuallyRequested = request.flags.hasFlag(FLAG_MANUAL_REQUEST)
        var fillDialogRequested =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) request.flags.hasFlag(
                FLAG_SUPPORTS_FILL_DIALOG
            ) else false

        val prefs = autofillPreferenceStore.reload()
        val offerToSave = prefs.enableSaving
        val enableIMERequests = prefs.enableIMERequests

        if (parser.packageNames.any { it == packageName || it in excludedPackages } ||
            prefs.isTargetBlocked(parser.packageNames, parser.webDomains)
        ) {
            logger.info { "Skipping autofill for excluded or blocked target: ${parser.packageNames}, ${parser.webDomains}" }
            callback.onSuccess(null)
            return
        }

        logger.debug { "Fill request config: compatMode: $compatModeRequested , manuallyRequested: $manuallyRequested, fillDialogRequested: $fillDialogRequested, offerToSave: $offerToSave" }

        // fill dialog is another undocumented and buggy Android autofill "feature" that is
        // unacceptable for human use, at least as of late 2023.
        // Best guess is that it is only designed to be used by password managers which do not
        // protect their stored credentials behind any authentication, or perhaps only behind some
        // sort of authentication that can occur in the background, such as a privileged
        // Google-owned service.
        // Thus we keep it disabled now but retain the code that might one-day enable it if Android
        // gets fixed.
        fillDialogRequested = false

        clientState.putBoolean("isCompatMode", compatModeRequested)
        clientState.putBoolean("isManualRequest", manuallyRequested)
        clientState.putBoolean("isFillDialogRequest", fillDialogRequested)
        parser.focusedAutofillId?.let { clientState.putParcelable("focusedAutofillId", it) }

        val fillResponseBuilder: FillResponse.Builder = FillResponse.Builder()
            .setClientState(clientState)

        val activityName =
            packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA).run {
                metaData.getString("com.keevault.flutter_autofill_service.ACTIVITY_NAME")
            } ?: "com.keevault.flutter_autofill_service_example.AutofillActivity"
        logger.debug { "got activity $activityName" }

        val hasSignInEmailField = parser.hasSignInEmailOrUsernameField()
        var saveInfoWasSet = false;
        if (offerToSave) {
            val guessedIds = SaveHelper.guessAutofillIdsForSave(parser)
            val neverIntentSender = IntentHelpers.getNeverIntentSender(
                activityName,
                parser.packageNames,
                parser.webDomains,
                applicationContext,
            )
            val saveInfo = createSaveInfo(
                clientState,
                guessedIds,
                allowDelayedUserOnly = hasSignInEmailField,
                neverIntentSender = neverIntentSender,
            )
            saveInfo?.let {
                fillResponseBuilder.setSaveInfo(it)
                saveInfoWasSet = true;
            }
        }

        // Do not launch main Flutter app if no password fields are found,
        // unless user manually forced a fill to a non-password form,
        // or there's a sign-in email field (multi-step login where password comes later)
        if (parser.fieldIds[AutofillInputType.Password].isNullOrEmpty() &&
            parser.fieldIds[AutofillInputType.NewPassword].isNullOrEmpty() &&
            !manuallyRequested
        ) {
            if (!hasSignInEmailField) {
                val detectedFields = parser.fieldIds.flatMap { it.value }.size
                logger.info { "Debug: No password fields detected ($detectedFields total). Non-manual request and no sign-in email field so aborting." }
                val response = if (saveInfoWasSet) fillResponseBuilder.build() else null
                callback.onSuccess(response)
                return
            }
            logger.info { "Debug: No password fields but sign-in email field detected. Proceeding with autofill for multi-step login." }
        }

        val startAuthIntent = IntentHelpers.getStartIntent(
            activityName,
            parser.packageNames,
            parser.webDomains,
            applicationContext,
            "/autofill",
            null
        )
        //startAuthIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) Can't start new task cos results will never be returned
        val pendingIntent: PendingIntent
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            pendingIntent = PendingIntent.getActivity(
                this,
                1230,
                startAuthIntent,
                PendingIntent.FLAG_CANCEL_CURRENT or PendingIntent.FLAG_MUTABLE
            )
        } else {
            @SuppressLint("UnspecifiedImmutableFlag")
            pendingIntent = PendingIntent.getActivity(
                this,
                1230,
                startAuthIntent,
                PendingIntent.FLAG_CANCEL_CURRENT
            )
        }
        val intentSender: IntentSender = pendingIntent.intentSender

        logger.debug { "startIntent:$startAuthIntent (${startAuthIntent.extras}) - sender: $intentSender" }

        // Build a FillResponse object that requires authentication.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val inlineRequest = if (enableIMERequests) {
                request.inlineSuggestionsRequest
            } else {
                null
            }
            val respondInline = (inlineRequest?.maxSuggestionCount ?: 0) >= 2
            val presentationMenu =
                RemoteViewsHelper.viewsWithAuth(packageName, useLabel, unlockDrawableId)
            val presentationInline = if (respondInline) InlinePresentationHelper.viewsWithAuth(
                useLabel,
                inlineRequest!!.inlinePresentationSpecs.first(),
                null,
                this,
                unlockDrawableId,
                false
            ) else null
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val presentationDialog = if (fillDialogRequested) presentationMenu else null
                val presentationBuilder =
                    Presentations.Builder().setMenuPresentation(presentationMenu)
                if (presentationInline != null) presentationBuilder.setInlinePresentation(
                    presentationInline
                )
                if (presentationDialog != null) {
                    presentationBuilder.setDialogPresentation(presentationDialog)
                    // In theory we should be able to set all the autofill ids here so when the user
                    // taps on any one of them they instantly see the fancy new dialog UI. However,
                    // at least in every example app I have found so far, it just makes the dialog
                    // appear when the app first loads. Additionally, there doesn't seem to be a way
                    // to enable an authentication step here so the user has to manually click on a
                    // field again and still click on a dataset result so overall it is far worse than
                    // the v1 autofill feature.
                    // fillResponseBuilder.setFillDialogTriggerIds(*autoFillIds.toTypedArray())
                }
                val presentations = presentationBuilder.build()
                fillResponseBuilder.setAuthentication(
                    autoFillIds.toTypedArray(),
                    intentSender,
                    presentations
                )
            } else {
                fillResponseBuilder.setAuthentication(
                    autoFillIds.toTypedArray(),
                    intentSender,
                    presentationMenu,
                )
            }
        } else {
            fillResponseBuilder.setAuthentication(
                autoFillIds.toTypedArray(),
                intentSender,
                RemoteViewsHelper.viewsWithAuth(packageName, useLabel, unlockDrawableId),
            )
        }
        logger.info {
            "remoteView for packageName: $packageName -- " +
                    "detected autofill packageNames: ${parser.packageNames} " +
                    "webDomains: ${parser.webDomains}" +
                    "autoFillIds: ${autoFillIds.size}"
        }

        try {
            callback.onSuccess(fillResponseBuilder.build())
        } catch (e: TransactionTooLargeException) {
            logger.error("Too many auto fill ids discovered ${autoFillIds.size} for ${parser.webDomains},  ${parser.packageNames}")
            throw RuntimeException(
                "Too many auto fill ids discovered ${autoFillIds.size} for " +
                        "${parser.webDomains},  ${parser.packageNames}",
                e
            )
        }
    }

    override fun onSaveRequest(request: SaveRequest, callback: SaveCallback) {
        logger.info { "onSaveRequest." }

        logger.trace { "Trying to fetch package info." }
        val activityName =
            packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA).run {
                metaData.getString("com.keevault.flutter_autofill_service.SAVE_ACTIVITY_NAME")
                    ?: metaData.getString("com.keevault.flutter_autofill_service.ACTIVITY_NAME")
            } ?: "com.keevault.flutter_autofill_service_example.AutofillActivity"
        logger.debug { "got activity $activityName" }

        val clientState = request.clientState ?: Bundle()
        val usernameId = clientState.getParcelable<AutofillId>("usernameId")
        val emailId = clientState.getParcelable<AutofillId>("emailId")
        val phoneId = clientState.getParcelable<AutofillId>("phoneId")
        val passwordId = clientState.getParcelable<AutofillId>("passwordId")
        var username: String? = null
        var email: String? = null
        var phone: String? = null
        var password: String? = null
        var packageNames: Set<String>? = null
        var webDomains: Set<WebDomain>? = null

        fun AssistStructure.ViewNode?.extractNonEmptyText(): String? {
            return try {
                this?.autofillValue?.takeIf { it.isText }?.textValue?.toString()?.takeIf { it.isNotBlank() }
            } catch (ex: IllegalStateException) {
                null
            }
        }

        request.fillContexts.reversed().forEach { context ->
            val parser = AssistStructureParser(context.structure)
            if (username == null) username = parser.findNodeByAutofillId(usernameId).extractNonEmptyText()
            if (email == null) email = parser.findNodeByAutofillId(emailId).extractNonEmptyText()
            if (phone == null) phone = parser.findNodeByAutofillId(phoneId).extractNonEmptyText()
            if (password == null) password = parser.findNodeByAutofillId(passwordId).extractNonEmptyText()

            // Fallback: assign each unmatched AutofillId to its highest-weighted type
            // so a single input isn't duplicated across username, email, and phone.
            val guessed = SaveHelper.guessAutofillIdsForSave(parser)
            val usedIds = mutableSetOf<AutofillId>()
            listOfNotNull(usernameId, emailId, phoneId, passwordId).forEach { usedIds.add(it) }

            if (password == null && guessed.passwordId != null && usedIds.add(guessed.passwordId)) {
                password = parser.findNodeByAutofillId(guessed.passwordId).extractNonEmptyText()
            }
            if (username == null && guessed.usernameId != null && usedIds.add(guessed.usernameId)) {
                username = parser.findNodeByAutofillId(guessed.usernameId).extractNonEmptyText()
            }
            if (email == null && guessed.emailId != null && usedIds.add(guessed.emailId)) {
                email = parser.findNodeByAutofillId(guessed.emailId).extractNonEmptyText()
            }
            if (phone == null && guessed.phoneId != null && usedIds.add(guessed.phoneId)) {
                phone = parser.findNodeByAutofillId(guessed.phoneId).extractNonEmptyText()
            }

            if (packageNames == null) {
                packageNames = parser.packageNames
            }
            if (webDomains == null) {
                webDomains = parser.webDomains
            }
        }
        val prefs = autofillPreferenceStore.reload()
        if (prefs.isTargetBlocked(packageNames ?: emptySet(), webDomains ?: emptySet())) {
            logger.info { "Skipping save request for blocked target: $packageNames, $webDomains" }
            callback.onSuccess()
            return
        }

        if (password.isNullOrBlank()) {
            logger.info { "Skipping save request with no non-empty password captured." }
            callback.onSuccess()
            return
        }

        val isCompatMode =
            if (clientState.containsKey("isCompatMode")) clientState.getBoolean("isCompatMode") else null

        val startIntent = IntentHelpers.getStartIntent(
            activityName,
            packageNames
                ?: setOf(),
            webDomains
                ?: setOf(),
            applicationContext,
            "/autofill_save",
            SaveInfoMetadata(username, email, phone, password, isCompatMode)
        )
        startIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(startIntent)

        // This apparently does nothing but Android docs say it is required.
        callback.onSuccess()
    }
}

@JsonClass(generateAdapter = true)
data class AutofillMetadata(
        val packageNames: Set<String>,
        val webDomains: Set<WebDomain>,
        val saveInfo: SaveInfoMetadata?,
        val focusedField: String? = null,
        val isPasswordFieldFocused: Boolean? = null,
        val formKind: String? = null,
) {
    companion object {
        const val EXTRA_NAME = "AutofillMetadata"

        private val moshi = Moshi.Builder()
                .build() as Moshi
        private val jsonAdapter
            get() =
                requireNotNull(moshi.adapter(AutofillMetadata::class.java))

        fun fromJsonString(json: String) =
                requireNotNull(jsonAdapter.fromJson(json))
    }

    fun toJson(): Any? = jsonAdapter.toJsonValue(this)
    fun toJsonString(): String = jsonAdapter.toJson(this)
}

@JsonClass(generateAdapter = true)
data class SaveInfoMetadata(
        val username: String?,
        val email: String?,
        val phone: String?,
        val password: String?,
        val isCompatMode: Boolean?
) {
    companion object {
        const val EXTRA_NAME = "SaveInfoMetadata"

        private val moshi = Moshi.Builder()
                .build() as Moshi
        private val jsonAdapter
            get() =
                requireNotNull(moshi.adapter(SaveInfoMetadata::class.java))

        fun fromJsonString(json: String) =
                requireNotNull(jsonAdapter.fromJson(json))
    }

    fun toJson(): Any? = jsonAdapter.toJsonValue(this)
    fun toJsonString(): String = jsonAdapter.toJson(this)
}

private val usernameHints = listOf(
        "username",
        "user-name",
        "user",
        "uname",
        "email",
        "e-mail",
        "emailaddress",
        "email-address",
        "email_address",
        "mail",
        "login",
        "user id",
)

private val passwordHints = listOf(
        "password",
        "passwort",
        "pswd",
        "passcode",
        "passphrase",
        "passwordauto",
)

private val blockHints = listOf(
        "search",
        "find",
        "filter",
        "recipient",
)

private val otpHints = listOf(
    "totp",
    "2fa",
    "mfa",
    "code",
)

private val phoneHints = listOf(
    "phone",
    "telephone",
    "mobile",
    "tel",
    "phone number",
    "phone_number",
    "phonenumber",
)

data class AutofillHeuristic(
        val weight: Int,
        val message: String?,
        val block: Boolean,
        val predicate: AssistStructure.ViewNode.(node: AssistStructure.ViewNode) -> Boolean
)

private fun MutableList<AutofillHeuristic>.heuristic(
        weight: Int,
        message: String? = null,
        block: Boolean? = false,
        predicate: AssistStructure.ViewNode.(node: AssistStructure.ViewNode) -> Boolean
) =
        add(AutofillHeuristic(weight, message, block ?: false, predicate))

private fun MutableList<AutofillHeuristic>.autofillHint(weight: Int, hint: String, block: Boolean? = false) =
        heuristic(weight, "aHint", block) { autofillHints?.contains(hint) == true }

private fun MutableList<AutofillHeuristic>.nonAutofillHint(weight: Int, matches: List<String>, block: Boolean? = false) =
        heuristic(weight, "naHint", block) { hint?.lowercase()?.let { h -> matches.any { it in h} } ?: false }

private fun MutableList<AutofillHeuristic>.idEntryExact(weight: Int, match: String, block: Boolean? = false) =
        heuristic(weight, "id=$match", block) { idEntry == match }

private fun MutableList<AutofillHeuristic>.idEntry(weight: Int, matches: List<String>, block: Boolean? = false) =
        heuristic(weight, "id", block) { idEntry?.lowercase()?.let { i -> matches.any { it in i} } ?: false }

private val nonTextInputTypes = listOf(
    "hidden",
    "submit",
    "button",
    "reset",
    "checkbox",
    "radio",
    "file",
    "image",
    "range",
    "color",
    "search",
)

private fun MutableList<AutofillHeuristic>.htmlAttribute(weight: Int, attr: String, value: String, block: Boolean? = false) =
        heuristic(weight, "html[$attr=$value]", block) { htmlInfo?.attributes?.firstOrNull { it.first?.lowercase() == attr && it.second?.lowercase() == value } != null }

private fun MutableList<AutofillHeuristic>.htmlAttributeContains(
        weight: Int,
        attrs: List<String>,
        matches: List<String>,
        block: Boolean? = false
) = heuristic(weight, "htmlAttrContains", block) {
    htmlInfo?.attributes?.any { attr ->
        val attrName = attr.first?.lowercase()
        val attrValue = attr.second?.lowercase()
        attrName != null && attrValue != null &&
                attrs.any { it == attrName } &&
                matches.any { m -> attrValue.contains(m) }
    } ?: false
}

private fun MutableList<AutofillHeuristic>.contentDescription(weight: Int, matches: List<String>, block: Boolean? = false) =
    heuristic(weight, "contentDescription", block) { contentDescription?.toString()?.lowercase()?.let { cd -> matches.contains(cd) } ?: false }

private fun MutableList<AutofillHeuristic>.defaults(hint: String, match: String) {
    // Could consider support for AUTOFILL_TYPE_DATE or AUTOFILL_TYPE_LIST in future if these are
    // ever used for things like Date of Birth or a pick-one-char-from-password dropdown but will
    // need to see real world examples of actual usage first.
    heuristic(10000, "not text", true) { autofillType != AUTOFILL_TYPE_TEXT}
    autofillHint(10000, "notApplicable", true)
    nonAutofillHint(10000, blockHints, true)
    idEntry(10000, blockHints, true)
    htmlHint(10000, "type", nonTextInputTypes, true)
    htmlAttributeContains(10000, listOf("name", "id"), blockHints, true)
    autofillHint(900, hint)
    idEntryExact(800, match)
    idEntry(700, listOf(match))
}

private fun MutableList<AutofillHeuristic>.htmlHint(weight: Int, attrName: String, matches: List<String>, block: Boolean? = false) {
    heuristic(weight, "htmlHints $attrName", block) { htmlInfo?.attributes
        ?.any {  it.first?.lowercase() == attrName && matches.any { m -> it.second?.lowercase() == m
        } } ?: false }
}

private fun MutableList<AutofillHeuristic>.htmlHints(matches: List<String>, block: Boolean? = false) {
    htmlHint(1000, "ua-autofill-hints", matches, block)
    htmlHint(900, "computed-autofill-hints", matches, block)
    htmlHint(800, "crowdsourcing-autofill-hints", matches, block)
    htmlHint(700, "crowdsourcing-predictions-autofill-hints", matches, block)
}

enum class AutofillInputType(val heuristics: List<AutofillHeuristic>) {
    Password(mutableListOf<AutofillHeuristic>().apply {
        defaults(View.AUTOFILL_HINT_PASSWORD, "password")
        autofillHint(10000, "newPassword", true)
        autofillHint(10000, "new-password", true)
        autofillHint(10000, "newUsername", true)
        htmlHints(listOf("pass", "password", "current-password", "current_password"))
        htmlAttribute(450, "autocomplete", "current-password")
        htmlAttribute(400, "type", "password")
        heuristic(240, "text variation password") { inputType.hasTextVariation(android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD) }
        heuristic(239, "text variation web password") { inputType.hasTextVariation(android.text.InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD) }
        heuristic(238, "text variation visible password") { inputType.hasTextVariation(android.text.InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD) }
        htmlAttributeContains(260, listOf("name", "id", "placeholder"), passwordHints)
        nonAutofillHint(200, passwordHints)
        contentDescription(300, passwordHints)
    }),
    Email(mutableListOf<AutofillHeuristic>().apply {
        defaults(View.AUTOFILL_HINT_EMAIL_ADDRESS, "mail")
        autofillHint(10000, "newPassword", true)
        autofillHint(10000, "newUsername", true)
        htmlHints(listOf("email", "email-address", "email_address", "emailaddress"))
        htmlAttribute(450, "type", "email")
        htmlAttribute(450, "autocomplete", "email")
        htmlAttribute(400, "type", "mail")
        htmlAttribute(350, "name", "email")
        htmlAttribute(350, "id", "email")
        htmlAttribute(320, "name", "mail")
        htmlAttributeContains(310, listOf("name", "id", "placeholder"), listOf("email", "e-mail", "emailaddress", "email_address"))
        heuristic(250, "hint=mail") { hint?.lowercase(Locale.ROOT)?.contains("mail") == true }
        heuristic(240, "text variation email") { inputType.hasFlag(android.text.InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS) }
        heuristic(239, "text variation web email") { inputType.hasFlag(android.text.InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS) }
        //TODO: In future might want to consider Email enum value both an existing and new username match?
    }),
    Phone(mutableListOf<AutofillHeuristic>().apply {
        defaults(View.AUTOFILL_HINT_PHONE, "phone")
        autofillHint(10000, "newPassword", true)
        autofillHint(10000, "newUsername", true)
        htmlHints(listOf("phone", "tel", "phone_number", "phonenumber"))
        htmlAttribute(450, "type", "tel")
        htmlAttribute(450, "autocomplete", "tel")
        htmlAttribute(350, "name", "phone")
        htmlAttribute(350, "id", "phone")
        htmlAttribute(350, "name", "tel")
        htmlAttribute(350, "name", "mobile")
        htmlAttributeContains(260, listOf("name", "id", "placeholder"), phoneHints)
        heuristic(240, "class phone") { inputType.hasFlag(android.text.InputType.TYPE_CLASS_PHONE) }
        nonAutofillHint(240, phoneHints)
        contentDescription(240, phoneHints)
    }),
    UserName(mutableListOf<AutofillHeuristic>().apply {
        defaults(View.AUTOFILL_HINT_USERNAME, "user")
        autofillHint(10000, "newPassword", true)
        autofillHint(10000, "newUsername", true)
        htmlHints(listOf("user", "username", "user-name", "user_name"))
        htmlAttribute(450, "autocomplete", "username")
        htmlAttribute(400, "name", "user")
        htmlAttribute(400, "name", "username")
        htmlAttribute(400, "id", "user")
        htmlAttribute(400, "id", "username")
        htmlAttribute(380, "name", "login")
        htmlAttribute(380, "id", "login")
        htmlAttribute(380, "name", "user_name")
        htmlAttribute(380, "name", "userid")
        htmlAttribute(380, "name", "user_id")
        htmlAttribute(380, "name", "account")
        htmlAttributeContains(280, listOf("name", "id", "placeholder", "aria-label"), usernameHints)
        nonAutofillHint(300, usernameHints)
        contentDescription(300, usernameHints)
    }),
    TOTP(mutableListOf<AutofillHeuristic>().apply {
        defaults("2faAppOTPCode", "totp")
        autofillHint(10000, "newPassword", true)
        autofillHint(10000, "newUsername", true)
        htmlAttribute(400, "name", "totp")
        htmlAttribute(400, "name", "code")
        nonAutofillHint(300, otpHints)
    }),
    NewUserName(mutableListOf<AutofillHeuristic>().apply {
        defaults("newUsername", "user")
        autofillHint(10000, "username", true)
        htmlHints(listOf("newusername", "new-username", "new_username"))
        htmlAttribute(400, "name", "user")
        htmlAttribute(400, "name", "username")
        htmlAttribute(400, "id", "user")
        htmlAttribute(400, "id", "username")
        htmlAttributeContains(280, listOf("name", "id", "placeholder"), usernameHints)
        nonAutofillHint(300, usernameHints)
        contentDescription(300, usernameHints)
    }),
    NewPassword(mutableListOf<AutofillHeuristic>().apply {
        defaults("newPassword", "password")
        autofillHint(900, "new-password")
        autofillHint(10000, "password", true)
        htmlHints(listOf("newpassword", "new-password", "new_password"))
        htmlAttribute(450, "autocomplete", "new-password")
        htmlAttribute(400, "type", "password")
        heuristic(240, "text variation password") { inputType.hasTextVariation(android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD) }
        heuristic(239, "text variation web password") { inputType.hasTextVariation(android.text.InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD) }
        heuristic(238, "text variation visible password") { inputType.hasTextVariation(android.text.InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD) }
        htmlAttributeContains(260, listOf("name", "id", "placeholder"), passwordHints)
        nonAutofillHint(200, passwordHints)
        contentDescription(300, passwordHints)
    }),
}

inline fun Int?.hasFlag(flag: Int) = this != null && flag and this == flag
inline fun Int?.hasTextVariation(variation: Int) =
    this != null &&
        (this and android.text.InputType.TYPE_MASK_CLASS) == android.text.InputType.TYPE_CLASS_TEXT &&
        (this and android.text.InputType.TYPE_MASK_VARIATION) == variation
inline fun Int.withFlag(flag: Int) = this or flag
inline fun Int.minusFlag(flag: Int) = this and flag.inv()

data class MatchedField(val heuristic: AutofillHeuristic, val autofillId: AutofillId)
