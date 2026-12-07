-dontwarn dalvik.system.VMStack
-dontwarn java.lang.**
-dontwarn javax.naming.**
-dontwarn sun.reflect.Reflection

-dontwarn ch.qos.logback.classic.Level
-dontwarn ch.qos.logback.classic.Logger
-dontwarn ch.qos.logback.classic.LoggerContext
-dontwarn ch.qos.logback.classic.spi.ILoggingEvent
-dontwarn ch.qos.logback.classic.spi.LoggingEvent

# Tinylog resolves LoggingProvider and writers via ServiceLoader and tinylog.properties;
# renaming org.tinylog.* breaks META-INF/services/org.tinylog.provider.LoggingProvider lookup.
-keep class org.tinylog.** { *; }
-keep interface org.tinylog.** { *; }
-keep class com.keevault.flutter_autofill_service.DynamicLevelLoggingProvider { *; }
