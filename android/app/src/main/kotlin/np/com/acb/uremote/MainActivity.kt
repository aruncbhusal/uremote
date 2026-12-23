
package np.com.acb.uremote

import android.content.Context
import android.hardware.ConsumerIrManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "np.com.acb.uremote/ir"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->

            when (call.method) {
                "getIrCapabilities" -> {
                    try {
                        val irManager = getSystemService(
                            Context.CONSUMER_IR_SERVICE
                        ) as? ConsumerIrManager

                        if (irManager == null) {
                            result.success(
                                mapOf(
                                    "serviceAvailable" to false,
                                    "hasIrEmitter" to false,
                                    "carrierFrequencyRanges" to emptyList<Map<String, Int>>()
                                )
                            )
                            return@setMethodCallHandler
                        }

                        val hasEmitter = irManager.hasIrEmitter()

                        val frequencyRanges = if (hasEmitter) {
                            irManager.getCarrierFrequencies()
                                ?.map { range ->
                                    mapOf(
                                        "minFrequency" to range.minFrequency,
                                        "maxFrequency" to range.maxFrequency
                                    )
                                } ?: emptyList()
                        } else {
                            emptyList()
                        }

                        result.success(
                            mapOf(
                                "serviceAvailable" to true,
                                "hasIrEmitter" to hasEmitter,
                                "carrierFrequencyRanges" to frequencyRanges
                            )
                        )
                    } catch (exception: Exception) {
                        result.error(
                            "IR_CAPABILITY_ERROR",
                            exception.message ?: "Unable to query IR hardware",
                            null
                        )
                    }
                }

                "transmit" -> {
                    try {
                        val arguments = call.arguments as? Map<*, *>

                        val frequency = (arguments?.get("frequency") as? Number)
                            ?.toInt()

                        val rawPattern = arguments?.get("pattern") as? List<*>

                        if (
                            frequency == null ||
                            rawPattern == null ||
                            rawPattern.isEmpty() ||
                            rawPattern.any { it !is Number }
                        ) {
                            result.error(
                                "INVALID_IR_ARGUMENTS",
                                "A frequency and non-empty integer pattern are required.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        val pattern = rawPattern.map {
                            (it as Number).toInt()
                        }

                        if (pattern.any { it <= 0 }) {
                            result.error(
                                "INVALID_IR_PATTERN",
                                "All mark and space durations must be positive.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        val totalDuration = pattern.sumOf { it.toLong() }

                        if (totalDuration >= 2_000_000L) {
                            result.error(
                                "IR_PATTERN_TOO_LONG",
                                "IR transmission must be shorter than two seconds.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        val irManager = getSystemService(
                            Context.CONSUMER_IR_SERVICE
                        ) as? ConsumerIrManager

                        if (irManager == null || !irManager.hasIrEmitter()) {
                            result.error(
                                "IR_EMITTER_UNAVAILABLE",
                                "No usable IR emitter was detected.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        val supported = irManager.getCarrierFrequencies()
                            ?.any { range ->
                                frequency in range.minFrequency..range.maxFrequency
                            } ?: false

                        if (!supported) {
                            result.error(
                                "UNSUPPORTED_IR_FREQUENCY",
                                "The requested carrier frequency is not supported.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        irManager.transmit(
                            frequency,
                            pattern.toIntArray()
                        )

                        result.success(true)

                    } catch (exception: SecurityException) {
                        result.error(
                            "IR_PERMISSION_ERROR",
                            exception.message ?: "IR transmission permission denied.",
                            null
                        )
                    } catch (exception: IllegalArgumentException) {
                        result.error(
                            "IR_TRANSMISSION_ERROR",
                            exception.message ?: "Invalid IR transmission parameters.",
                            null
                        )
                    } catch (exception: Exception) {
                        result.error(
                            "IR_TRANSMISSION_ERROR",
                            exception.message ?: "IR transmission failed.",
                            null
                        )
                    }
                }

                else -> result.notImplemented()
            }
        }
    }
}
