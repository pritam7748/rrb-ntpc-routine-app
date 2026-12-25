# Routine — Universal Daily Routine, Classic Alarm & Study Tracker

যেকোনো পরীক্ষা (SSC, Railway, Banking, UPSC, WBCS, State PSC, NEET, JEE, Board Exams, University) বা দৈনন্দিন কাজের জন্য তৈরি একটি আধুনিক, সুরক্ষিত এবং নির্ভরযোগ্য **Routine** মোবাইল অ্যাপ।

> **লক্ষ্য:** ল্যাপটপে ভারি কোনো SDK (Android Studio বা Flutter) ছাড়াই **GitHub Actions ক্লাউডে স্বয়ংক্রিয়ভাবে Release APK (`Routine.apk`)** বিল্ড হবে।

---

## অ্যাপটির মূল বৈশিষ্ট্যসমূহ

1. **ব্যাকগ্রাউন্ড ও অ্যাপ কেটে দিলেও ঠিক সময়ে অ্যালার্ম (`Native AlarmClock Engine`):**
   - অ্যান্ড্রয়েডের সর্বোচ্চ অগ্রাধিকারপ্রাপ্ত `AlarmManager.setAlarmClock()` ও `ForegroundService` (`stopWithTask="false"`) ব্যবহার করা হয়েছে।
   - অ্যাপ ব্যাকগ্রাউন্ডে থাকুক, রিসেন্ট অ্যাপস থেকে সোয়াইপ করে কেটে দিন, স্ক্রিন বন্ধ থাকুক বা ফোন রিস্টার্ট করুন — রুটিনের সময়মতো অ্যালার্ম ঠিকই বাজবে।
   - রুটিন রিপিট হলে (Every day / Weekdays / নির্দিষ্ট দিন) অ্যাপ না খুললেও স্বয়ংক্রিয়ভাবে পরের দিনের অ্যালার্ম সেট হয়ে যায়।

2. **পুরনো মেকানিক্যাল অ্যালার্ম ঘড়ির সাউন্ড (`classic_alarm.wav`):**
   - আসল টুইন-বেল (twin-bell) অ্যালার্ম ঘড়ির মতো *TRRRRRRING! TRRRRRRING!* সাউন্ড — আপনি নিজে বন্ধ না করা পর্যন্ত লুপ করে বাজতেই থাকবে ও ভাইব্রেট করবে।
   - মিডিয়া ভলিউম বা ফোন সাইলেন্ট থাকলেও `USAGE_ALARM` স্ট্রিমে বাজে।

3. **সবার জন্য ইউনিভার্সাল রুটিন ও লক্ষ্য কাস্টমাইজেশন:**
   - হোম স্ক্রিন বা সেটিংস থেকে যেকোনো পরীক্ষার নাম বা দৈনন্দিন লক্ষ্য সেট করা যাবে।
   - ক্যাটেগরিভিত্তিক রুটিন, লাইভ কাউন্টডাউন (`in 3h 15m`), `Every day` / `Weekdays` / `Once` প্রিসেট।

4. **নতুন কাস্টম "Routine" লোগো ও আধুনিক অ্যানিমেটেড UI:**
   - টুইন-বেল ক্লাসিক অ্যালার্ম ঘড়ির থিমে তৈরি কাস্টম অ্যাডাপ্টিভ লোগো (mdpi–xxxhdpi + monochrome notification icon)।
   - পালসিং রিং ও শেকিং বেল অ্যানিমেশন, এবং Wake-up Math Challenge।

5. **PIN ও Fingerprint সিকিউরিটি:**
   - ৪-সংখ্যার পিন লক ও ফিঙ্গারপ্রিন্ট আনলক (ভুল পিনে শেক অ্যানিমেশন ও হ্যাপটিক ফিডব্যাক)।

6. **Study Log (আজ কী পড়লাম):**
   - যেকোনো পরীক্ষার বিষয়, টপিক, সময়, প্রশ্ন/MCQ সংখ্যা, নোট, কনফিডেন্স স্টার ও রিভিশন ফ্ল্যাগ সংরক্ষণ।

---

## GitHub Actions দিয়ে APK বিল্ড ও ডাউনলোড

1. `D:\projects\rrb_ntpc_routine_app` ফোল্ডারের আপডেট করা সব ফাইল GitHub রিপোজিটরিতে (`pritam7748/rrb-ntpc-routine-app`) আপলোড/পুশ করুন।
   - বিশেষভাবে পুরনো `android/app/src/main/kotlin/com/rrb/` ফোল্ডার, `assets/audio/rrb_alarm.wav`, `android/app/src/main/res/raw/rrb_alarm.wav`, এবং `lib/widgets/ntpc_countdown_card.dart` ডিলিট করে নতুন ফাইলগুলো রাখুন।
2. GitHub-এর **Actions** ট্যাবে যান — `Build & Release Routine APK` স্বয়ংক্রিয়ভাবে চলবে।
3. সবুজ টিকচিহ্ন (✅) এলে নিচের **Artifacts** সেকশন থেকে **`Routine_App`** (`Routine.apk`) ডাউনলোড করুন।
4. পুরনো APK আনইনস্টল করে নতুন **`Routine`** অ্যাপটি ইনস্টল করুন।
5. ইনস্টল করার পর **Settings** ট্যাবে গিয়ে নিচের পারমিশনগুলো সবুজ (✅) করে নিন:
   - **Notifications**
   - **Exact Alarms**
   - **Full-Screen Alarm Alert** (Android 14+)
   - **Unrestricted Battery** (Xiaomi/Realme/Oppo/Vivo/Samsung ফোনে ব্যাকগ্রাউন্ডে অ্যালার্ম নিশ্চিত করতে অবশ্যই দরকার!)
6. **Routines** ট্যাবে **`Test (5s)`** বাটনে চাপ দিয়ে সাথে সাথে অ্যাপটি কেটে দিন — ঠিক ৫ সেকেন্ড পর পুরনো ঘড়ির মতো অ্যালার্ম বেজে উঠবে!
