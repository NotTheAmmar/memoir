package com.keevault.flutter_autofill_service

import android.R.attr.value
import android.annotation.SuppressLint
import android.app.Activity
import android.app.Activity.RESULT_OK
import android.app.PendingIntent
import android.app.assist.AssistStructure
import android.content.Context
import android.content.Intent
import android.content.IntentSender
import android.content.pm.PackageManager
import android.content.res.Resources
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.service.autofill.Dataset
import android.service.autofill.Field
import android.service.autofill.FillResponse
import android.service.autofill.Presentations
import android.view.autofill.AutofillId
import android.view.autofill.AutofillManager
import android.view.autofill.AutofillManager.EXTRA_AUTHENTICATION_RESULT
import android.view.autofill.AutofillManager.EXTRA_AUTHENTICATION_RESULT_EPHEMERAL_DATASET
import android.view.autofill.AutofillValue
import android.view.inputmethod.InlineSuggestionsRequest
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import com.keevault.flutter_autofill_service.InlinePresentationHelper.viewsWithNoAuth
import com.keevault.flutter_autofill_service.IntentHelpers.getStartIntent
import com.keevault.flutter_autofill_service.SaveHelper.createSaveInfo
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry
import io.github.oshai.kotlinlogging.KotlinLogging
import org.tinylog.Level


private val logger = KotlinLogging.logger {}

data class PwDataset(
    val label: String,
    val username: String,
    val password: String,
    val email: String = "",
    val phone: String = ""
) {
    fun valueForType(type: AutofillInputType): String = when (type) {
        AutofillInputType.Password, AutofillInputType.NewPassword -> password
        AutofillInputType.Email -> email.ifBlank { username }
        AutofillInputType.Phone -> phone.ifBlank { username }
        AutofillInputType.TOTP -> ""
        AutofillInputType.UserName, AutofillInputType.NewUserName ->
            username.ifBlank { email }.ifBlank { phone }
    }

    val displaySubtitle: String
        get() = username.ifBlank { email }.ifBlank { phone }
}

class FlutterAutofillPluginImpl(val context: Context) : MethodCallHandler,
    PluginRegistry.ActivityResultListener, PluginRegistry.NewIntentListener, ActivityAware {

    companion object {
        // some creative way so we have some more or less unique result code? 🤷️
        val REQUEST_CODE_SET_AUTOFILL_SERVICE =
            FlutterAutofillPlugin::class.java.hashCode() and 0xffff

    }

    private val autofillManager by lazy {
        requireNotNull(context.getSystemService(AutofillManager::class.java))
    }
    private val autofillPreferenceStore by lazy { AutofillPreferenceStore.getInstance(context) }
    private var requestSetAutofillServiceResult: Result? = null

    private var activityBinding: ActivityPluginBinding? = null
    private val activity get() = activityBinding?.activity
    private var lastIntent: Intent? = null
        get() = field ?: activity?.intent

    override fun onMethodCall(call: MethodCall, result: Result) {
        logger.debug { "got autofillPreferences: ${autofillPreferenceStore.autofillPreferences}" }
        when (call.method) {
            "hasAutofillServicesSupport" ->
                result.success(true)

            "hasEnabledAutofillServices" ->
                result.success(
                    try {
                        autofillManager.hasEnabledAutofillServices()
                    } catch (e: RuntimeException) {
                        false
                    }
                )

            "disableAutofillServices" -> {
                autofillManager.disableAutofillServices()
                result.success(null)
            }

            "requestSetAutofillService" -> {
                val intent = Intent(Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE)
                intent.data = Uri.parse("package:com.example.android.autofill.service")
                logger.debug { "enableService(): intent=$intent" }
                requestSetAutofillServiceResult = result
                requireNotNull(activity) { "No Activity available." }
                    .startActivityForResult(
                        intent,
                        REQUEST_CODE_SET_AUTOFILL_SERVICE
                    )
                // result will be delivered in onActivityResult!
            }
            // method available while we are handling an autofill request.
            "getAutofillMetadata" -> {
                val baseMetadata = lastIntent?.getStringExtra(
                    AutofillMetadata.EXTRA_NAME
                )?.let(AutofillMetadata.Companion::fromJsonString)
                val structureParcel: AssistStructure? =
                    activity?.intent?.extras?.getParcelable(AutofillManager.EXTRA_ASSIST_STRUCTURE)
                        ?: lastIntent?.extras?.getParcelable(
                            AutofillManager.EXTRA_ASSIST_STRUCTURE
                        )
                val clientState: Bundle? =
                    activity?.intent?.extras?.getParcelable(AutofillManager.EXTRA_CLIENT_STATE)
                        ?: lastIntent?.extras?.getParcelable(
                            AutofillManager.EXTRA_CLIENT_STATE
                        )
                val metadata = if (baseMetadata != null && structureParcel != null) {
                    val initialFocusedId = clientState?.getParcelable<AutofillId>("focusedAutofillId")
                    val formContext = AssistStructureParser(structureParcel, initialFocusedId).detectFormContext()
                    baseMetadata.copy(
                        focusedField = baseMetadata.focusedField ?: formContext.focusedField,
                        isPasswordFieldFocused = baseMetadata.isPasswordFieldFocused ?: formContext.isPasswordFieldFocused,
                        formKind = if (formContext.formKind != AutofillFormKind.unknown) {
                            formContext.formKind.name
                        } else {
                            baseMetadata.formKind
                        },
                    )
                } else {
                    baseMetadata
                }
                logger.debug { "Got metadata: ${hideSensitiveMetadata(metadata)}" }
                result.success(metadata?.toJson())
            }

            "fillRequestedAutomatic" -> {
                val mode = lastIntent?.getStringExtra(
                    "autofill_mode"
                )
                result.success(mode == "/autofill")
            }

            "fillRequestedInteractive" -> {
                val mode = lastIntent?.getStringExtra(
                    "autofill_mode"
                )
                result.success(mode == "/autofill_select")
            }
            "fillRequestedGenerate" -> {
                val mode = lastIntent?.getStringExtra(
                    "autofill_mode"
                )
                result.success(mode == "/autofill_generate")
            }
            "fillRequestedNever" -> {
                val mode = lastIntent?.getStringExtra(
                    "autofill_mode"
                )
                result.success(mode == "/autofill_never")
            }
            // Single dataset - must be sent only in response to an authenticated dataset request ("Use a different entry")
            "resultWithDataset" -> {
                resultWithDataset(call, result)
            }
            // List of datasets - user must then select which one they want to be filled
            // null indicates we are declining to look for any matches
            "resultWithDatasets" -> {
                val sets = call.argument<List<Map<String, String>>>("datasets")
                val list = sets?.map { m ->
                    val label = m["label"]
                    val username = m["username"]
                    val password = m["password"]
                    if (label != null && username != null && password != null) {
                        PwDataset(
                            label = label,
                            username = username,
                            password = password,
                            email = m["email"] ?: "",
                            phone = m["phone"] ?: "",
                        )
                    } else {
                        throw IllegalArgumentException("Invalid dataset object.")
                    }
                }
                if (list == null) {
                    resultWithNullDataset(result)
                } else {
                    resultWithDatasets(list, result)
                }
            }

            "getPreferences" -> {
                result.success(
                    autofillPreferenceStore.autofillPreferences.toJsonValue()
                )
            }

            "setPreferences" -> {
                val prefs = call.argument<Map<String, Any>>("preferences")?.let { data ->
                    AutofillPreferences.fromJsonValue(data)
                } ?: throw IllegalArgumentException("Invalid preferences object.")
                autofillPreferenceStore.autofillPreferences = prefs

                // Make sure we have the latest log level configuration
                val provider =
                    org.tinylog.provider.ProviderRegistry.getLoggingProvider() as? DynamicLevelLoggingProvider
                provider?.activeLevel =
                    if (autofillPreferenceStore.autofillPreferences.enableDebug) Level.TRACE else Level.OFF
                result.success(true)
            }

            "onSaveComplete" -> {
                // Clearing the lastIntent allows the consumer's code to know if a save request has already been handled.
                lastIntent = null
                activity?.finish()
                result.success(null)
            }

            "cancelAutofill" -> {
                lastIntent = null
                activity?.let {
                    it.setResult(Activity.RESULT_CANCELED)
                    it.finish()
                }
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    private fun hideSensitiveMetadata(metadata: AutofillMetadata?): String {
        if (metadata == null) return ""
        return "names: ${metadata.packageNames}, domains: ${metadata.webDomains}, focused: ${metadata.focusedField}, formKind: ${metadata.formKind}, compatMode: ${metadata.saveInfo?.isCompatMode}"
    }

    private fun getDrawable(name: String): Int {
        val resources: Resources = context.resources
        return resources.getIdentifier(
            name, "drawable",
            context.packageName
        )
    }

    private fun resultWithDataset(call: MethodCall, result: Result) {
        val label = call.argument<String>("label") ?: "Autofill"
        val username = call.argument<String>("username") ?: ""
        val email = call.argument<String>("email") ?: ""
        val phone = call.argument<String>("phone") ?: ""
        val password = call.argument<String>("password") ?: ""
        if (password.isBlank()) {
            logger.warn { "No known password." }
        }
        resultWithDataset(PwDataset(label, username, password, email, phone), result)
    }

    private fun resultWithNullDataset(result: Result) {
        val activity = this.activity
        if (activity == null) {
            result.success(false)
            return
        }
        val replyIntent = Intent()

        // Official docs say we must return null but the API does not allow this. Thus I am
        // guessing that I must omit the entire EXTRA_AUTHENTICATION_RESULT data item
        //.apply {
        //putExtra<Parcelable>(EXTRA_AUTHENTICATION_RESULT, null as Parcelable)
        //}

        lastIntent = null
        activity.setResult(RESULT_OK, replyIntent)
        activity.finish()
        result.success(true)
    }

    private fun resultWithDatasets(pwDatasets: List<PwDataset>, result: Result) {

        val structureParcel: AssistStructure? =
            lastIntent?.extras?.getParcelable(AutofillManager.EXTRA_ASSIST_STRUCTURE)
                ?: activity?.intent?.extras?.getParcelable(
                    AutofillManager.EXTRA_ASSIST_STRUCTURE
                )

        val clientState: Bundle =
            lastIntent?.extras?.getParcelable(AutofillManager.EXTRA_CLIENT_STATE)
                ?: activity?.intent?.extras?.getParcelable(
                    AutofillManager.EXTRA_CLIENT_STATE
                ) ?: Bundle()

        val activity = this.activity
        if (structureParcel == null || activity == null) {
            logger.info { "No structure or activity available. (activity: $activity)" }
            activity?.let {
                it.setResult(Activity.RESULT_CANCELED)
                it.finish()
            }
            result.success(false)
            return
        }

        val initialFocusedId = clientState.getParcelable<AutofillId>("focusedAutofillId")
        val structure = AssistStructureParser(structureParcel, initialFocusedId)
        val formContext = structure.detectFormContext()
        var totalToReturn = 0
        val isManualRequest = clientState.getBoolean("isManualRequest", false)
        val focusedId = structure.focusedAutofillId

        logger.debug { "isManualRequest: $isManualRequest" }
        logger.debug { "focusedId: $focusedId" }
        logger.debug { "structure: $structure" }
        logger.info { "packageName: ${context.packageName}" }

        var autoFillIdPasswordMatched: AutofillId? = null
        var autoFillIdUsernameMatched: AutofillId? = null
        var autoFillIdEmailMatched: AutofillId? = null
        var autoFillIdPhoneMatched: AutofillId? = null
        val guessedIds = SaveHelper.guessAutofillIdsForSave(structure)

        val remoteViews = {
            RemoteViewsHelper.viewsWithNoAuth(
                context.packageName, "Fill Me"
            )
        }

        val metaData = context.packageManager.getApplicationInfo(
            context.packageName,
            PackageManager.GET_META_DATA
        ).metaData
        val serviceShortName =
            metaData.getString("com.keevault.flutter_autofill_service.service_short_name")
                ?.trim()
                .orEmpty()
        val selectAnotherEntryLabel =
            metaData.getString("com.keevault.flutter_autofill_service.select_another_entry")
                ?: "Use a different entry"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val (isFillDialogRequest, inlineRequest: InlineSuggestionsRequest?, maxInlineSuggestionCount) =
                extractClientState(
                    clientState
                )

            // Ignore IMEs that only allow one item because we require at least two
            val respondInline = maxInlineSuggestionCount >= 2

            val fillResponseBuilder = FillResponse.Builder().apply {

                // Even though Android will sometimes fall back to using the non-IME representation,
                // it prevents us from returning more than the maximum number of datasets so we just
                // have to hope that the user doesn't use an IME with a low limit.
                pwDatasets.take(if (respondInline) maxInlineSuggestionCount - 1 else 10).forEachIndexed { i, pw ->
                    val builder = createDatasetBuilder(
                        remoteViews,
                        respondInline,
                        inlineRequest,
                        isFillDialogRequest
                    )
                    builder.apply {
                        setId("test ${pw.username} ${pw.password} ${pw.label}")

                        val filledAutofillIds = mutableSetOf<AutofillId>()
                        if (isManualRequest && focusedId != null) {
                            val focusedType = structure.fieldIds.entries.find { it.value.any { mf -> mf.autofillId == focusedId } }?.key
                            if (focusedType != null) {
                                val valueForFocused = pw.valueForType(focusedType)
                                if (valueForFocused.isNotBlank()) {
                                    val focusedField = structure.fieldIds[focusedType]?.find { it.autofillId == focusedId }
                                    if (focusedField != null) {
                                        filledAutofillIds.add(focusedId)
                                        configureDataset(
                                            pw.label,
                                            null,
                                            respondInline && i < maxInlineSuggestionCount - 1,
                                            isFillDialogRequest,
                                            valueForFocused,
                                            inlineRequest,
                                            i,
                                            false,
                                            focusedField,
                                            pw.displaySubtitle
                                        )
                                    }
                                }
                            }
                        }
                        structure.fieldIds.flatMap { mapEntry ->
                            mapEntry.value.map { mapEntry.key to it }
                        }.sortedByDescending { it.second.heuristic.weight }
                            .forEach allIds@{ (type, field) ->
                                val isNewAutofillId = filledAutofillIds.add(field.autofillId)
                                logger.debug {
                                    "Adding data set at weight ${field.heuristic.weight} for ${
                                        type.toString().padStart(10)
                                    } for ${field.autofillId} '${field.heuristic.message}' ${"Ignored".takeIf { !isNewAutofillId } ?: ""}"
                                }

                                if (!isNewAutofillId) {
                                    return@allIds
                                }

                                // We may select different autofillIDs for each dataset (although unlikely) but for save purposes,
                                // Android only allows us to select one set of autofillIDs. We pick the first one that contains
                                // any match. Again, there is a small chance this will differ from the set we select when we have
                                // no data available but there aren't likely to be many situations where that actually happens.
                                if (autoFillIdPasswordMatched == null && (type == AutofillInputType.Password || type == AutofillInputType.NewPassword)) {
                                    autoFillIdPasswordMatched = field.autofillId
                                } else if (autoFillIdEmailMatched == null && type == AutofillInputType.Email) {
                                    autoFillIdEmailMatched = field.autofillId
                                } else if (autoFillIdPhoneMatched == null && type == AutofillInputType.Phone) {
                                    autoFillIdPhoneMatched = field.autofillId
                                } else if (autoFillIdUsernameMatched == null && (type == AutofillInputType.UserName || type == AutofillInputType.NewUserName)) {
                                    autoFillIdUsernameMatched = field.autofillId
                                }

                                val autoFillValue = pw.valueForType(type)
                                configureDataset(
                                    pw.label,
                                    null,
                                    respondInline && i < maxInlineSuggestionCount - 1,
                                    isFillDialogRequest,
                                    autoFillValue,
                                    inlineRequest,
                                    i,
                                    false,
                                    field,
                                    pw.displaySubtitle
                                )
                            }
                    }
                    // If we have no fields in the parsed structure then we won't have added them to the builder.
                    // So far we've only seen this happen when the user forces an autofill operation for a field
                    // that would not normally be considered for autofill. More investigation is needed to
                    // discover if there are steps we can take to reject their efforts at an earlier stage
                    // or if we could modify the structure parser to better match with whatever field they
                    // forced upon us. For now, we just make sure we don't crash.
                    val dataset = try { builder.build() } catch (e: IllegalStateException) {
                        null
                    }
                    if (dataset != null) {
                        addDataset(dataset)
                        totalToReturn++
                    }
                }
                if (totalToReturn > 0) {
                    val matchHeaderDrawableName =
                        metaData.getString("com.keevault.flutter_autofill_service.match_header_drawable_name")
                    val drawableId =
                        if (matchHeaderDrawableName != null) getDrawable(matchHeaderDrawableName) else R.drawable.ic_info_24dp
                    val header = RemoteViews(
                        context.packageName,
                        R.layout.multidataset_service_list_item
                    ).apply {
                        val countSuffix = if (totalToReturn == 1) "" else "es"
                        val headerText = if (serviceShortName.isNotEmpty()) {
                            "$totalToReturn $serviceShortName match$countSuffix"
                        } else {
                            "$totalToReturn Match$countSuffix"
                        }
                        setTextViewText(R.id.text, headerText)
                        setImageViewResource(R.id.icon, drawableId)
                    }
                    setHeader(header)

                    if (isFillDialogRequest && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        setFillDialogTriggerIds(*structure.autoFillIds.toTypedArray())
                        setDialogHeader(header)
                    }
                }
            }

            val activityName =
                metaData.getString("com.keevault.flutter_autofill_service.ACTIVITY_NAME")
                    ?: "com.keevault.flutter_autofill_service_example.AutofillActivity"
            logger.debug { "got activity $activityName" }
            val selectAnotherDatasets = buildSelectAnotherDatasets(
                structure = structure,
                formContext = formContext,
                activityName = activityName,
                metaData = metaData,
                selectAnotherEntryLabel = selectAnotherEntryLabel,
                inlineRequest = inlineRequest,
                isFillDialogRequest = isFillDialogRequest,
                useModernApi = true,
            )
            selectAnotherDatasets.forEach { fillResponseBuilder.addDataset(it) }

            val neverIntentSender = IntentHelpers.getNeverIntentSender(
                activityName,
                structure.packageNames,
                structure.webDomains,
                context,
            )

            val saveInfo = createSaveInfo(
                clientState,
                guessedIds,
                SaveFieldIds(
                    usernameId = autoFillIdUsernameMatched,
                    emailId = autoFillIdEmailMatched,
                    phoneId = autoFillIdPhoneMatched,
                    passwordId = autoFillIdPasswordMatched,
                ),
                allowDelayedUserOnly = structure.hasSignInEmailOrUsernameField(),
                neverIntentSender = neverIntentSender,
            )

            if (selectAnotherDatasets.isEmpty() && totalToReturn <= 0 && saveInfo == null) {
                resultWithNullDataset(result)
                return
            }

            fillResponseBuilder.setClientState(clientState)
            saveInfo?.let { fillResponseBuilder.setSaveInfo(it) }
            val fillResponse = fillResponseBuilder.build()
            val replyIntent = Intent().apply {
                // Send the data back to the service.
                putExtra(EXTRA_AUTHENTICATION_RESULT, fillResponse)
            }

            activity.setResult(RESULT_OK, replyIntent)

        } else {

            val fillResponseBuilder = FillResponse.Builder().apply {

                pwDatasets.take(10).forEachIndexed { i, pw ->
                    val builder = Dataset.Builder(remoteViews())
                    builder.apply {
                        setId("test ${pw.username} ${pw.password} ${pw.label}")

                        val filledAutofillIds = mutableSetOf<AutofillId>()
                        if (isManualRequest && focusedId != null) {
                            val focusedType = structure.fieldIds.entries.find { it.value.any { mf -> mf.autofillId == focusedId } }?.key
                            if (focusedType != null) {
                                val valueForFocused = pw.valueForType(focusedType)
                                if (valueForFocused.isNotBlank()) {
                                    val focusedField = structure.fieldIds[focusedType]?.find { it.autofillId == focusedId }
                                    if (focusedField != null) {
                                        filledAutofillIds.add(focusedId)
                                        configureDatasetPreS(
                                            pw.label,
                                            null,
                                            valueForFocused,
                                            focusedField,
                                            pw.displaySubtitle
                                        )
                                    }
                                }
                            }
                        }
                        structure.fieldIds.flatMap { mapEntry ->
                            mapEntry.value.map { mapEntry.key to it }
                        }.sortedByDescending { it.second.heuristic.weight }
                            .forEach allIds@{ (type, field) ->
                                val isNewAutofillId = filledAutofillIds.add(field.autofillId)
                                logger.debug {
                                    "Adding data set at weight ${field.heuristic.weight} for ${
                                        type.toString().padStart(10)
                                    } for ${field.autofillId} '${field.heuristic.message}' ${"Ignored".takeIf { !isNewAutofillId } ?: ""}"
                                }

                                if (!isNewAutofillId) {
                                    return@allIds
                                }

                                // We may select different autofillIDs for each dataset (although unlikely) but for save purposes,
                                // Android only allows us to select one set of autofillIDs. We pick the first one that contains
                                // any match. Again, there is a small chance this will differ from the set we select when we have
                                // no data available but there aren't likely to be many situations where that actually happens.
                                if (autoFillIdPasswordMatched == null && (type == AutofillInputType.Password || type == AutofillInputType.NewPassword)) {
                                    autoFillIdPasswordMatched = field.autofillId
                                } else if (autoFillIdEmailMatched == null && type == AutofillInputType.Email) {
                                    autoFillIdEmailMatched = field.autofillId
                                } else if (autoFillIdPhoneMatched == null && type == AutofillInputType.Phone) {
                                    autoFillIdPhoneMatched = field.autofillId
                                } else if (autoFillIdUsernameMatched == null && (type == AutofillInputType.UserName || type == AutofillInputType.NewUserName)) {
                                    autoFillIdUsernameMatched = field.autofillId
                                }

                                val autoFillValue = pw.valueForType(type)
                                configureDatasetPreS(
                                    pw.label,
                                    null,
                                    autoFillValue,
                                    field,
                                    pw.displaySubtitle
                                )
                            }
                        }
                        val dataset = try { builder.build() } catch (e: IllegalStateException) { null }
                        if (dataset != null) {
                            addDataset(dataset)
                            totalToReturn++
                        }
                    }
                if (totalToReturn > 0) {
                    val matchHeaderDrawableName =
                        metaData.getString("com.keevault.flutter_autofill_service.match_header_drawable_name")
                    val drawableId =
                        if (matchHeaderDrawableName != null) getDrawable(matchHeaderDrawableName) else R.drawable.ic_info_24dp
                    val header = RemoteViews(
                        context.packageName,
                        R.layout.multidataset_service_list_item
                    ).apply {
                        val countSuffix = if (totalToReturn == 1) "" else "es"
                        val headerText = if (serviceShortName.isNotEmpty()) {
                            "$totalToReturn $serviceShortName match$countSuffix"
                        } else {
                            "$totalToReturn Match$countSuffix"
                        }
                        setTextViewText(R.id.text, headerText)
                        setImageViewResource(R.id.icon, drawableId)
                    }
                    setHeader(header)
                }
            }

            val activityName =
                metaData.getString("com.keevault.flutter_autofill_service.ACTIVITY_NAME")
                    ?: "com.keevault.flutter_autofill_service_example.AutofillActivity"
            logger.debug { "got activity $activityName" }
            val selectAnotherDatasets = buildSelectAnotherDatasets(
                structure = structure,
                formContext = formContext,
                activityName = activityName,
                metaData = metaData,
                selectAnotherEntryLabel = selectAnotherEntryLabel,
                useModernApi = false,
            )
            selectAnotherDatasets.forEach { fillResponseBuilder.addDataset(it) }

            val neverIntentSender = IntentHelpers.getNeverIntentSender(
                activityName,
                structure.packageNames,
                structure.webDomains,
                context,
            )

            val saveInfo = createSaveInfo(
                clientState,
                guessedIds,
                SaveFieldIds(
                    usernameId = autoFillIdUsernameMatched,
                    emailId = autoFillIdEmailMatched,
                    phoneId = autoFillIdPhoneMatched,
                    passwordId = autoFillIdPasswordMatched,
                ),
                allowDelayedUserOnly = structure.hasSignInEmailOrUsernameField(),
                neverIntentSender = neverIntentSender,
            )

            if (selectAnotherDatasets.isEmpty() && totalToReturn <= 0 && saveInfo == null) {
                resultWithNullDataset(result)
                return
            }

            fillResponseBuilder.setClientState(clientState)
            saveInfo?.let { fillResponseBuilder.setSaveInfo(it) }
            val fillResponse = fillResponseBuilder.build()
            val replyIntent = Intent().apply {
                // Send the data back to the service.
                putExtra(EXTRA_AUTHENTICATION_RESULT, fillResponse)
            }

            activity.setResult(RESULT_OK, replyIntent)
        }
        lastIntent = null
        activity.finish()
        result.success(true)
    }

    private fun resultWithDataset(pwDataset: PwDataset, result: Result) {
        val structureParcel: AssistStructure? =
            activity?.intent?.extras?.getParcelable(AutofillManager.EXTRA_ASSIST_STRUCTURE)
                ?: lastIntent?.extras?.getParcelable(
                    AutofillManager.EXTRA_ASSIST_STRUCTURE
                )

        val clientState: Bundle =
            activity?.intent?.extras?.getParcelable(AutofillManager.EXTRA_CLIENT_STATE)
                ?: lastIntent?.extras?.getParcelable(
                    AutofillManager.EXTRA_CLIENT_STATE
                ) ?: Bundle()

        val activity = this.activity
        if (structureParcel == null || activity == null) {
            logger.info { "No structure or activity available. (activity: $activity)" }
            activity?.let {
                it.setResult(Activity.RESULT_CANCELED)
                it.finish()
            }
            result.success(false)
            return
        }
        val initialFocusedId = clientState.getParcelable<AutofillId>("focusedAutofillId")
        val structure = AssistStructureParser(structureParcel, initialFocusedId)
        val focusedId = structure.focusedAutofillId
        logger.debug { "structure: $structure" }
        logger.info { "packageName: ${context.packageName}" }

        val remoteViews = {
            RemoteViewsHelper.viewsWithNoAuth(
                context.packageName, "Fill Me"
            )
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val (isFillDialogRequest, inlineRequest: InlineSuggestionsRequest?, maxInlineSuggestionCount) = extractClientState(
                clientState
            )

            // Ignore IMEs that only allow one item because we require at least two.
            val respondInline = maxInlineSuggestionCount >= 2

            val builder =
                createDatasetBuilder(remoteViews, respondInline, inlineRequest, isFillDialogRequest)
            builder.apply {
                setId("test ${pwDataset.username} ${pwDataset.password} ${pwDataset.label}")
                val filledAutofillIds = mutableSetOf<AutofillId>()

                if (focusedId != null) {
                    val focusedType = structure.fieldIds.entries
                        .find { it.value.any { mf -> mf.autofillId == focusedId } }?.key
                    if (focusedType != null) {
                        val valueForFocused = pwDataset.valueForType(focusedType)
                        if (valueForFocused.isNotBlank()) {
                            val focusedField = structure.fieldIds[focusedType]
                                ?.find { it.autofillId == focusedId }
                            if (focusedField != null) {
                                filledAutofillIds.add(focusedId)
                                configureDataset(
                                    pwDataset.label,
                                    null,
                                    respondInline,
                                    isFillDialogRequest,
                                    valueForFocused,
                                    inlineRequest,
                                    -1,
                                    false,
                                    focusedField,
                                    pwDataset.displaySubtitle
                                )
                            }
                        }
                    }
                }

                structure.fieldIds.flatMap { entry ->
                    entry.value.map { entry.key to it }
                }.sortedByDescending { it.second.heuristic.weight }.forEach allIds@{ (type, field) ->
                    val autoFillValue = pwDataset.valueForType(type)
                    if (autoFillValue.isEmpty()) {
                        return@allIds
                    }
                    val isNewAutofillId = filledAutofillIds.add(field.autofillId)
                    logger.debug {
                        "Adding data set at weight ${field.heuristic.weight} for ${
                            type.toString().padStart(10)
                        } for ${field.autofillId} ${field.heuristic.message} ${"Ignored".takeIf { !isNewAutofillId } ?: ""}"
                    }

                    if (!isNewAutofillId) {
                        return@allIds
                    }

                    configureDataset(
                        pwDataset.label,
                        null,
                        respondInline,
                        isFillDialogRequest,
                        autoFillValue,
                        inlineRequest,
                        -1,
                        false,
                        field,
                        pwDataset.displaySubtitle
                    )

                }
            }
            val datasetResponse = try {
                builder.build()
            } catch (e: IllegalStateException) {
                logger.warn { "No fillable fields matched in single-dataset selection: $e" }
                resultWithNullDataset(result)
                return
            }

            val replyIntent = Intent().apply {
                // Return under EXTRA_AUTHENTICATION_RESULT for universal support across Android 12+ and 13+.
                putExtra(EXTRA_AUTHENTICATION_RESULT, datasetResponse)
            }

            activity.setResult(RESULT_OK, replyIntent)
        } else {
            val builder = Dataset.Builder(remoteViews())
            builder.apply {
                setId("test ${pwDataset.username} ${pwDataset.password} ${pwDataset.label}")
                val filledAutofillIds = mutableSetOf<AutofillId>()
                structure.fieldIds.flatMap { entry ->
                    entry.value.map { entry.key to it }
                }.sortedByDescending { it.second.heuristic.weight }
                    .forEach allIds@{ (type, field) ->
                        val autoFillValue = pwDataset.valueForType(type)
                        if (autoFillValue.isEmpty()) {
                            return@allIds
                        }
                        val isNewAutofillId = filledAutofillIds.add(field.autofillId)
                        logger.debug {
                            "Adding data set at weight ${field.heuristic.weight} for ${
                                type.toString().padStart(10)
                            } for ${field.autofillId} ${field.heuristic.message} ${"Ignored".takeIf { !isNewAutofillId } ?: ""}"
                        }

                        if (!isNewAutofillId) {
                            return@allIds
                        }

                        configureDatasetPreS(
                            pwDataset.label,
                            null,
                            autoFillValue,
                            field,
                            pwDataset.displaySubtitle
                        )

                    }
            }
            val datasetResponse = try {
                builder.build()
            } catch (e: IllegalStateException) {
                logger.warn { "No fillable fields matched in single-dataset selection: $e" }
                resultWithNullDataset(result)
                return
            }

            val replyIntent = Intent().apply {
                putExtra(EXTRA_AUTHENTICATION_RESULT, datasetResponse)
            }

            activity.setResult(RESULT_OK, replyIntent)
        }
        lastIntent = null
        activity.finish()
        result.success(true)
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private fun createDatasetBuilder(
        remoteViews: () -> RemoteViews,
        respondInline: Boolean,
        inlineRequest: InlineSuggestionsRequest?,
        isFillDialogRequest: Boolean
    ): Dataset.Builder {
        val presentations = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val presentationBuilder = Presentations.Builder().setMenuPresentation(remoteViews())
            if (respondInline) presentationBuilder.setInlinePresentation(
                viewsWithNoAuth(
                    "Fill me",
                    inlineRequest!!.inlinePresentationSpecs.first(), null, context, false,
                )!!
            )
            if (isFillDialogRequest) presentationBuilder.setDialogPresentation(remoteViews())
            presentationBuilder.build()
        } else {
            null
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Dataset.Builder(presentations!!)
        } else Dataset.Builder(remoteViews())
        return builder
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private fun extractClientState(clientState: Bundle): Triple<Boolean, InlineSuggestionsRequest?, Int> {
        val isFillDialogRequest =
            if (clientState.containsKey("isFillDialogRequest")) clientState.getBoolean("isFillDialogRequest") else false

        if (!autofillPreferenceStore.autofillPreferences.enableIMERequests) {
            return Triple(isFillDialogRequest, null, 0)
        }

        val inlineRequest: InlineSuggestionsRequest? =
            // We need authentication to work(!) so inline suggestions are only possible on S+
            lastIntent?.extras?.getParcelable(AutofillManager.EXTRA_INLINE_SUGGESTIONS_REQUEST)
                ?: activity?.intent?.extras?.getParcelable(
                    AutofillManager.EXTRA_INLINE_SUGGESTIONS_REQUEST
                )

        val maxInlineSuggestionCount = inlineRequest?.maxSuggestionCount ?: 0

        return Triple(isFillDialogRequest, inlineRequest, maxInlineSuggestionCount)
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private fun Dataset.Builder.configureDataset(
        label: String,
        drawableId: Int?,
        respondInline: Boolean,
        dialogFillEnabled: Boolean,
        autoFillValue: String?,
        inlineRequest: InlineSuggestionsRequest?,
        datasetIndex: Int,
        isPinned: Boolean,
        field: MatchedField,
        subtitle: String? = null
    ) {
        val menuPresentation = RemoteViewsHelper.viewsForEntry(
            context.packageName, label, subtitle, drawableId
        )
        val inlinePresentation =
            if (respondInline) {
                viewsWithNoAuth(
                    label,
                    inlineRequest!!.inlinePresentationSpecs.elementAtOrElse(
                        datasetIndex
                    ) { inlineRequest.inlinePresentationSpecs.last() },
                    null,
                    context,
                    isPinned,
                    if (isPinned) pinnedIcon() else R.drawable.ic_person_24dp,
                    !isPinned,
                    subtitle,
                )
            } else null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val fieldBuilder = Field.Builder()
                .setValue(AutofillValue.forText(autoFillValue))
            val presentationsBuilder = Presentations.Builder()
            presentationsBuilder.setMenuPresentation(menuPresentation)
            if (inlinePresentation != null) {
                presentationsBuilder.setInlinePresentation(
                    inlinePresentation
                )
            }
            if (dialogFillEnabled) {
                presentationsBuilder.setDialogPresentation(
                    menuPresentation
                )
            }
            fieldBuilder.setPresentations(presentationsBuilder.build())
            setField(field.autofillId, fieldBuilder.build())
        } else {
            if (inlinePresentation != null) {
                setValue(
                    field.autofillId,
                    AutofillValue.forText(autoFillValue),
                    menuPresentation,
                    inlinePresentation
                )
            } else {
                setValue(
                    field.autofillId,
                    AutofillValue.forText(autoFillValue),
                    menuPresentation
                )
            }
        }
    }

    private fun pinnedIcon(): Int {
        val metaData = context.packageManager.getApplicationInfo(
            context.packageName,
            PackageManager.GET_META_DATA
        ).metaData
        val pinnedDrawableName =
            metaData.getString("com.keevault.flutter_autofill_service.pinned_drawable_name")
        return if (pinnedDrawableName != null) getDrawable(pinnedDrawableName) else R.drawable.ic_lock_24dp
    }

    private fun Dataset.Builder.configureDatasetPreS(
        label: String,
        drawableId: Int?,
        autoFillValue: String?,
        field: MatchedField,
        subtitle: String? = null
    ) {
        val menuPresentation = RemoteViewsHelper.viewsForEntry(
            context.packageName, label, subtitle, drawableId
        )
        setValue(
            field.autofillId,
            AutofillValue.forText(autoFillValue),
            menuPresentation
        )
    }

    /**
     * Builds field-bucketed "Choose another credential" datasets (password fields vs.
     * identifier fields) so `/autofill_select` knows accurately whether the user tapped a
     * password box even in Chromium WebViews where `ViewNode.isFocused` is unset.
     */
    private fun buildSelectAnotherDatasets(
        structure: AssistStructureParser,
        formContext: FormContext,
        activityName: String,
        metaData: Bundle,
        selectAnotherEntryLabel: String,
        inlineRequest: InlineSuggestionsRequest? = null,
        isFillDialogRequest: Boolean = false,
        useModernApi: Boolean,
    ): List<Dataset> {
        val bestById = structure.bestMatchedFields()
        val passwordFields = mutableListOf<MatchedField>()
        val identifierFields = mutableListOf<MatchedField>()
        bestById.values.forEach { (type, field) ->
            if (type == AutofillInputType.Password || type == AutofillInputType.NewPassword) {
                passwordFields.add(field)
            } else {
                identifierFields.add(field)
            }
        }

        val selectAnotherEntryDrawableName =
            metaData.getString("com.keevault.flutter_autofill_service.select_another_entry_drawable_name")
        val drawableId = if (selectAnotherEntryDrawableName != null) {
            getDrawable(selectAnotherEntryDrawableName)
        } else {
            R.drawable.ic_baseline_playlist_add_24
        }

        val generateLabel =
            metaData.getString("com.keevault.flutter_autofill_service.generate_password")
                ?: "Generate password"
        val generateDrawableName =
            metaData.getString("com.keevault.flutter_autofill_service.generate_password_drawable_name")
        val generateDrawableId = if (generateDrawableName != null) {
            getDrawable(generateDrawableName)
        } else {
            R.drawable.ic_lock_24dp
        }

        val datasets = mutableListOf<Dataset>()
        if (passwordFields.isNotEmpty() && formContext.formKind != AutofillFormKind.login) {
            buildBucketedActionDataset(
                fields = passwordFields,
                isPasswordBucket = true,
                requestCode = 1234,
                autofillMode = "/autofill_generate",
                datasetId = "test generate password",
                activityName = activityName,
                structure = structure,
                formContext = formContext,
                drawableId = generateDrawableId,
                label = generateLabel,
                inlineRequest = inlineRequest,
                isFillDialogRequest = isFillDialogRequest,
                useModernApi = useModernApi,
            )?.let { datasets.add(it) }
        }

        buildBucketedActionDataset(
            fields = passwordFields,
            isPasswordBucket = true,
            requestCode = 1231,
            autofillMode = "/autofill_select",
            datasetId = "test pick another password",
            activityName = activityName,
            structure = structure,
            formContext = formContext,
            drawableId = drawableId,
            label = selectAnotherEntryLabel,
            inlineRequest = inlineRequest,
            isFillDialogRequest = isFillDialogRequest,
            useModernApi = useModernApi,
        )?.let { datasets.add(it) }

        buildBucketedActionDataset(
            fields = identifierFields,
            isPasswordBucket = false,
            requestCode = 1233,
            autofillMode = "/autofill_select",
            datasetId = "test pick another identifier",
            activityName = activityName,
            structure = structure,
            formContext = formContext,
            drawableId = drawableId,
            label = selectAnotherEntryLabel,
            inlineRequest = inlineRequest,
            isFillDialogRequest = isFillDialogRequest,
            useModernApi = useModernApi,
        )?.let { datasets.add(it) }

        return datasets
    }

    private fun buildBucketedActionDataset(
        fields: List<MatchedField>,
        isPasswordBucket: Boolean,
        requestCode: Int,
        autofillMode: String,
        datasetId: String,
        activityName: String,
        structure: AssistStructureParser,
        formContext: FormContext,
        drawableId: Int,
        label: String,
        inlineRequest: InlineSuggestionsRequest?,
        isFillDialogRequest: Boolean,
        useModernApi: Boolean,
    ): Dataset? {
        if (fields.isEmpty()) return null

        val bucketContext = formContext.copy(
            focusedField = if (isPasswordBucket) "Password" else "Identifier",
            isPasswordFieldFocused = isPasswordBucket,
        )
        val startIntent = getStartIntent(
            activityName,
            structure.packageNames,
            structure.webDomains,
            context,
            autofillMode,
            null,
            bucketContext,
        )
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_CANCEL_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_CANCEL_CURRENT
        }
        val intentSender = PendingIntent.getActivity(context, requestCode, startIntent, flags).intentSender

        return try {
            Dataset.Builder().apply {
                fields.forEach { field ->
                    if (useModernApi && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        configureDataset(
                            label,
                            drawableId,
                            inlineRequest != null,
                            isFillDialogRequest,
                            null,
                            inlineRequest,
                            -1,
                            true,
                            field,
                        )
                    } else {
                        configureDatasetPreS(
                            label,
                            drawableId,
                            null,
                            field,
                        )
                    }
                }
                setId(datasetId)
                setAuthentication(intentSender)
            }.build()
        } catch (e: IllegalStateException) {
            logger.warn { "Failed to add action dataset ($datasetId): $e" }
            null
        }
    }

    override fun onNewIntent(intent: Intent): Boolean {
        lastIntent = intent
        logger.info {
            "We got a new intent. $intent (extras: ${
                intent.extras?.keySet()?.map {
                    it to intent.extras?.get(
                        it
                    )
                }
            })"
        }
        return false
    }


    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        logger.debug {
            "got activity result for $requestCode" +
                    " (our: $REQUEST_CODE_SET_AUTOFILL_SERVICE) result: $resultCode"
        }
        if (requestCode == REQUEST_CODE_SET_AUTOFILL_SERVICE) {
            requestSetAutofillServiceResult?.let { result ->
                requestSetAutofillServiceResult = null
                result.success(resultCode == RESULT_OK)
            } ?: logger.warn { "Got activity result, but did not have a requestResult set." }
            return true
        }
        return false
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        lastIntent = binding.activity.intent
        binding.addActivityResultListener(this)
        binding.addOnNewIntentListener(this)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding?.removeOnNewIntentListener(this)
        activityBinding = null
        lastIntent = null
    }

    override fun onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity()
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }
}

class FlutterAutofillPlugin : FlutterPlugin, ActivityAware {

    private var impl: FlutterAutofillPluginImpl? = null
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val channel =
            MethodChannel(binding.binaryMessenger, "com.keevault/flutter_autofill_service")
        impl = FlutterAutofillPluginImpl(binding.applicationContext)
        channel.setMethodCallHandler(impl)
        this.channel = channel
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    @SuppressLint("NewApi")
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        impl?.onAttachedToActivity(binding)
    }

    @SuppressLint("NewApi")
    override fun onDetachedFromActivityForConfigChanges() {
        impl?.onDetachedFromActivityForConfigChanges()
    }

    @SuppressLint("NewApi")
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        impl?.onReattachedToActivityForConfigChanges(binding)
    }

    @SuppressLint("NewApi")
    override fun onDetachedFromActivity() {
        impl?.onDetachedFromActivity()
    }
}
