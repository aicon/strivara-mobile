package com.aicon.strivara.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup
import android.widget.Button
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import com.aicon.strivara.R

class StrivaraWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        appWidgetId = intent?.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val options = StrivaraWidgetStore.readEnabledTypesCatalog(this)
        if (options.isEmpty()) {
            Toast.makeText(
                this,
                getString(R.string.strivara_widget_configure_empty),
                Toast.LENGTH_LONG,
            ).show()
            finish()
            return
        }

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(48, 48, 48, 48)
            setBackgroundColor(0xFF0B1220.toInt())
        }

        val title = TextView(this).apply {
            text = getString(R.string.strivara_widget_configure_title)
            textSize = 22f
            setTextColor(0xFFFFFFFF.toInt())
        }
        val subtitle = TextView(this).apply {
            text = getString(R.string.strivara_widget_configure_subtitle)
            textSize = 14f
            setTextColor(0xFF9CA3AF.toInt())
            setPadding(0, 16, 0, 32)
        }

        val radioGroup = RadioGroup(this).apply {
            orientation = RadioGroup.VERTICAL
        }
        options.forEachIndexed { index, option ->
            val button = RadioButton(this).apply {
                id = index + 1
                text = option.name
                tag = option.id
                setTextColor(0xFFFFFFFF.toInt())
                textSize = 16f
                setPadding(8, 24, 8, 24)
            }
            radioGroup.addView(button)
            if (index == 0) {
                radioGroup.check(button.id)
            }
        }

        val save = Button(this).apply {
            text = getString(R.string.strivara_widget_configure_save)
            setOnClickListener {
                val selectedId = radioGroup.checkedRadioButtonId
                val selected = radioGroup.findViewById<RadioButton>(selectedId)
                val typeId = selected?.tag as? String
                if (typeId.isNullOrBlank()) {
                    Toast.makeText(
                        this@StrivaraWidgetConfigureActivity,
                        getString(R.string.strivara_widget_configure_select),
                        Toast.LENGTH_SHORT,
                    ).show()
                    return@setOnClickListener
                }
                StrivaraWidgetStore.setConfiguredType(
                    this@StrivaraWidgetConfigureActivity,
                    appWidgetId,
                    typeId,
                )
                val manager = AppWidgetManager.getInstance(this@StrivaraWidgetConfigureActivity)
                StrivaraWidgetUpdater.update(
                    this@StrivaraWidgetConfigureActivity,
                    manager,
                    intArrayOf(appWidgetId),
                )
                val result = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                setResult(RESULT_OK, result)
                finish()
            }
        }

        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f,
            )
            addView(radioGroup)
        }

        root.addView(title)
        root.addView(subtitle)
        root.addView(scroll)
        root.addView(
            save,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = 32
                gravity = Gravity.BOTTOM
            },
        )
        setContentView(root)
    }
}
