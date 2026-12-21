# WorkManager instantiates Room's WorkDatabase_Impl and ListenableWorker
# subclasses via reflection; keep their constructors under R8 full mode.
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class * extends androidx.work.ListenableWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}
-keep class com.wally.wally_mobile.sms.CatchUpWorker { *; }
-keep class com.wally.wally_mobile.sms.LiveDrainWorker { *; }
-keep class com.wally.wally_mobile.sms.NotificationSortWorker { *; }
-keep class com.wally.wally_mobile.sms.ToSortActionReceiver { *; }
-keep class com.wally.wally_mobile.sms.ToSortNotifier { *; }
