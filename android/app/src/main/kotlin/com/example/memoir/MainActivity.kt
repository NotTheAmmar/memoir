package com.example.memoir

import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        disableAutofillRecursively(window.decorView)
    }

    override fun onPostResume() {
        super.onPostResume()
        // FlutterView sets IMPORTANT_FOR_AUTOFILL_YES in its constructor after
        // onCreate(), so re-apply exclusion once the Flutter view tree is attached.
        disableAutofillRecursively(window.decorView)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            disableAutofillRecursively(window.decorView)
        }
    }

    private fun disableAutofillRecursively(view: View) {
        view.importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
        if (view is ViewGroup) {
            for (i in 0 until view.childCount) {
                disableAutofillRecursively(view.getChildAt(i))
            }
        }
    }
}
