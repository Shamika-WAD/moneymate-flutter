package lk.moneymate.app

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val WIDGET_CHANNEL = "lk.moneymate.app/widget"
private const val PREFS = "FlutterSharedPreferences"

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val manager = AppWidgetManager.getInstance(applicationContext)
        val provider = ComponentName(applicationContext, MoneyMateWidget::class.java)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {

                    "update" -> result.success(MoneyMateWidget.updateForAll(applicationContext))

                    "pin" -> {
                        if (manager.getAppWidgetIds(provider).isNotEmpty()) {
                            MoneyMateWidget.updateForAll(applicationContext)
                            result.success(true)
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            manager.isRequestPinAppWidgetSupported
                        ) {
                            manager.requestPinAppWidget(provider, null, null)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }

                    "diagnose" -> {
                        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
                        result.success(
                            mapOf(
                                "placed" to manager.getAppWidgetIds(provider).size,
                                "pinSupported" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                    manager.isRequestPinAppWidgetSupported),
                                "sdk" to Build.VERSION.SDK_INT,
                                "hasData" to (prefs.getString(
                                    "flutter.moneymate.widget.spent", null
                                ) != null),
                                "channel" to WIDGET_CHANNEL
                            )
                        )
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
