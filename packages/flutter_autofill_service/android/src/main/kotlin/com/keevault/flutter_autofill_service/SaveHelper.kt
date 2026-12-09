package com.keevault.flutter_autofill_service

import android.content.IntentSender
import android.os.Bundle
import android.service.autofill.SaveInfo
import android.view.autofill.AutofillId
import io.github.oshai.kotlinlogging.KotlinLogging

private val logger = KotlinLogging.logger {}

data class SaveFieldIds(
    val usernameId: AutofillId? = null,
    val emailId: AutofillId? = null,
    val phoneId: AutofillId? = null,
    val passwordId: AutofillId? = null,
)

object SaveHelper {
    fun createSaveInfo(
        clientState: Bundle,
        guessed: SaveFieldIds,
        matched: SaveFieldIds = SaveFieldIds(),
        allowDelayedUserOnly: Boolean = false,
        neverIntentSender: IntentSender? = null,
    ): SaveInfo? {
        if (guessed.passwordId == null &&
            matched.passwordId == null &&
            clientState.getParcelable<AutofillId>("passwordId") == null &&
            !allowDelayedUserOnly
        ) {
            return null
        }

        if (guessed.passwordId == null &&
            guessed.usernameId == null &&
            guessed.emailId == null &&
            guessed.phoneId == null &&
            matched.usernameId == null &&
            matched.emailId == null
        ) {
            return null
        }

        if (matched.usernameId?.let { guessed.usernameId != null && it != guessed.usernameId } == true) {
            logger.warn { "AutofillId of matched entry username differs from our guessed ID" }
        }
        if (matched.passwordId?.let { guessed.passwordId != null && it != guessed.passwordId } == true) {
            logger.warn { "AutofillId of matched entry password differs from our guessed ID" }
        }

        val usernameId = clientState.getParcelable<AutofillId>("usernameId")
            ?: matched.usernameId ?: guessed.usernameId
        val emailId = clientState.getParcelable<AutofillId>("emailId")
            ?: matched.emailId ?: guessed.emailId
        val phoneId = clientState.getParcelable<AutofillId>("phoneId")
            ?: matched.phoneId ?: guessed.phoneId
        val passwordId = clientState.getParcelable<AutofillId>("passwordId")
            ?: matched.passwordId ?: guessed.passwordId

        usernameId?.let { clientState.putParcelable("usernameId", it) }
        emailId?.let { clientState.putParcelable("emailId", it) }
        phoneId?.let { clientState.putParcelable("phoneId", it) }
        passwordId?.let { clientState.putParcelable("passwordId", it) }

        val primaryUserId = usernameId ?: emailId ?: phoneId
        val optionalIds = listOfNotNull(usernameId, emailId, phoneId)
            .distinct()
            .filter { it != primaryUserId && it != passwordId }
            .toTypedArray()

        val builder: SaveInfo.Builder
        if (primaryUserId != null && passwordId != null) {
            var saveType = SaveInfo.SAVE_DATA_TYPE_PASSWORD or SaveInfo.SAVE_DATA_TYPE_USERNAME
            if (emailId != null) {
                saveType = saveType or SaveInfo.SAVE_DATA_TYPE_EMAIL_ADDRESS
            }
            builder = SaveInfo.Builder(saveType, arrayOf(primaryUserId, passwordId))
                .setFlags(SaveInfo.FLAG_SAVE_ON_ALL_VIEWS_INVISIBLE)
        } else if (primaryUserId != null && allowDelayedUserOnly) {
            val saveType = if (usernameId == null && emailId != null) {
                SaveInfo.SAVE_DATA_TYPE_EMAIL_ADDRESS
            } else {
                SaveInfo.SAVE_DATA_TYPE_USERNAME
            }
            builder = SaveInfo.Builder(saveType, arrayOf(primaryUserId))
                .setFlags(SaveInfo.FLAG_DELAY_SAVE)
        } else if (passwordId != null) {
            builder = SaveInfo.Builder(SaveInfo.SAVE_DATA_TYPE_PASSWORD, arrayOf(passwordId))
                .setFlags(SaveInfo.FLAG_SAVE_ON_ALL_VIEWS_INVISIBLE)
        } else {
            return null
        }

        if (optionalIds.isNotEmpty()) {
            builder.setOptionalIds(optionalIds)
        }
        if (neverIntentSender != null) {
            builder.setNegativeAction(SaveInfo.NEGATIVE_BUTTON_STYLE_NEVER, neverIntentSender)
        }

        return builder.build()
    }

    /**
     * Assigns each detected [AutofillId] to its highest-weighted [AutofillInputType]
     * so a single input isn't duplicated across username/email/phone slots.
     */
    fun guessAutofillIdsForSave(parser: AssistStructureParser): SaveFieldIds {
        val claimedIds = mutableSetOf<AutofillId>()
        val bestTypeById = linkedMapOf<AutofillId, AutofillInputType>()

        parser.fieldIds.flatMap { entry ->
            entry.value.map { entry.key to it }
        }.sortedByDescending { it.second.heuristic.weight }
            .forEach { (type, field) ->
                if (claimedIds.add(field.autofillId)) {
                    bestTypeById[field.autofillId] = type
                }
            }

        fun pickFirst(vararg types: AutofillInputType): AutofillId? {
            for (targetType in types) {
                val found = bestTypeById.entries.firstOrNull { it.value == targetType }?.key
                if (found != null) return found
            }
            return null
        }

        val passwordId = pickFirst(AutofillInputType.NewPassword, AutofillInputType.Password)
        val usernameId = pickFirst(AutofillInputType.NewUserName, AutofillInputType.UserName)
        val emailId = pickFirst(AutofillInputType.Email)
        val phoneId = pickFirst(AutofillInputType.Phone)

        return SaveFieldIds(
            usernameId = usernameId,
            emailId = emailId,
            phoneId = phoneId,
            passwordId = passwordId,
        )
    }
}
