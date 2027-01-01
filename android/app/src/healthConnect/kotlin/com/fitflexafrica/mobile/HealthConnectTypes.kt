package com.fitflexafrica.mobile

import androidx.health.connect.client.records.ExerciseSessionRecord as Ex

// Health Connect's exercise types as FitFlex activity types (ACTIVITY_TYPES in
// fitflex-functions activity-service.mjs). What FitFlex has no name for is
// "other"; it is never guessed.
object HealthConnectTypes {
    fun activityType(type: Int): String = when (type) {
        Ex.EXERCISE_TYPE_WALKING -> "walking"
        Ex.EXERCISE_TYPE_RUNNING, Ex.EXERCISE_TYPE_RUNNING_TREADMILL -> "running"
        Ex.EXERCISE_TYPE_BIKING, Ex.EXERCISE_TYPE_BIKING_STATIONARY -> "cycling"
        Ex.EXERCISE_TYPE_HIKING -> "hiking"
        Ex.EXERCISE_TYPE_SWIMMING_POOL, Ex.EXERCISE_TYPE_SWIMMING_OPEN_WATER -> "swimming"
        Ex.EXERCISE_TYPE_STRENGTH_TRAINING, Ex.EXERCISE_TYPE_WEIGHTLIFTING,
        Ex.EXERCISE_TYPE_CALISTHENICS -> "strength"
        Ex.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING, Ex.EXERCISE_TYPE_BOOT_CAMP -> "hiit"
        Ex.EXERCISE_TYPE_EXERCISE_CLASS, Ex.EXERCISE_TYPE_DANCING -> "group_class"
        Ex.EXERCISE_TYPE_YOGA, Ex.EXERCISE_TYPE_PILATES -> "mobility"
        Ex.EXERCISE_TYPE_STRETCHING -> "stretching"
        Ex.EXERCISE_TYPE_SOCCER, Ex.EXERCISE_TYPE_BASKETBALL, Ex.EXERCISE_TYPE_VOLLEYBALL,
        Ex.EXERCISE_TYPE_TENNIS, Ex.EXERCISE_TYPE_TABLE_TENNIS, Ex.EXERCISE_TYPE_BADMINTON,
        Ex.EXERCISE_TYPE_SQUASH, Ex.EXERCISE_TYPE_RUGBY, Ex.EXERCISE_TYPE_CRICKET,
        Ex.EXERCISE_TYPE_HANDBALL, Ex.EXERCISE_TYPE_BOXING, Ex.EXERCISE_TYPE_MARTIAL_ARTS,
        Ex.EXERCISE_TYPE_GOLF -> "sports"
        else -> "other"
    }
}
