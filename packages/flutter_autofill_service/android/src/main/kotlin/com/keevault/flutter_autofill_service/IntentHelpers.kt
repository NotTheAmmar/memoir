package com.keevault.flutter_autofill_service

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.IntentSender
import android.os.Build

object IntentHelpers {
    fun getStartIntent(
        activityName: String,
        packageNames: Set<String>,
        webDomains: Set<WebDomain>,
        context: Context,
        autofillMode: String,
        saveInfo: SaveInfoMetadata?,
        formContext: FormContext? = null,
    ): Intent {
        val startIntent = Intent()
        startIntent.setClassName(context, activityName)
        startIntent.putExtra("autofill_mode", autofillMode)

        // We serialize to string, because custom Parcelable classes can't be used for cross-app messages
        // https://stackoverflow.com/a/39478479/109219
        startIntent.putExtra(
                AutofillMetadata.EXTRA_NAME,
                AutofillMetadata(
                    packageNames = packageNames,
                    webDomains = webDomains,
                    saveInfo = saveInfo,
                    focusedField = formContext?.focusedField,
                    isPasswordFieldFocused = formContext?.isPasswordFieldFocused,
                    formKind = formContext?.formKind?.name,
                ).toJsonString()
        )

        // Make the intent explicit to allow mutability
        startIntent.setPackage(context.packageName)

        // Note: Do not make a pending intent immutable by using PendingIntent.FLAG_IMMUTABLE
        // as the platform needs to fill in the authentication arguments.

        return startIntent
    }

    /**
     * Builds an [IntentSender] for Android's `SaveInfo.NEGATIVE_BUTTON_STYLE_NEVER`
     * so tapping "Never" on the system save bar blocks the site/app directly.
     */
    fun getNeverIntentSender(
        activityName: String,
        packageNames: Set<String>,
        webDomains: Set<WebDomain>,
        context: Context,
    ): IntentSender {
        val intent = getStartIntent(
            activityName,
            packageNames,
            webDomains,
            context,
            "/autofill_never",
            null,
        )
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_CANCEL_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            @SuppressLint("UnspecifiedImmutableFlag")
            PendingIntent.FLAG_CANCEL_CURRENT
        }
        return PendingIntent.getActivity(context, 1232, intent, flags).intentSender
    }
}