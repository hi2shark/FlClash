
-keep class com.hi2shark.hi2nw.models.** { *; }

-keep class com.hi2shark.hi2nw.service.models.** { *; }

# Gson serializes the observation and its run identity by field name.
-keep class com.hi2shark.hi2nw.ServiceStateMachine$Observation { *; }
-keep class com.hi2shark.hi2nw.common.RunId { *; }
