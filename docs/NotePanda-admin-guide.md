# NotePanda admin guide

## Phone par notification kaise bhejein

1. Android phone mein sign in karein. Notifications khol kar Phone alerts mein Enable dabayein aur Android permission allow karein. Android Settings → Apps → NotePanda → Notifications mein Study updates channel bhi on hona chahiye. Android mein Do Not Disturb, battery restrictions, force stop aur Google Play Services delivery ko affect kar sakte hain.
2. Admin → Push notifications kholein. Title, message, notification type aur Open screen select karein. Study material ke liye /study choose karein. Sirf public announcements likhein. Phone lock screen par bhi message nazar aa sakta hai.
3. Pehli dafa Recipients mein Test · my account only rakhein. Ye signed-in admin account ke sab subscribed devices ko target karta hai. Preview and send dabayein. Audience aur destination dobara dekh kar Send notification confirm karein.
4. Notification panel se tap karke destination check karein. App khuli ho, background mein ho aur normally band ho, teeno halaton mein test karein. Send history mein info button se OneSignal status dekhein. Accepted ka matlab provider ne request li hai. Device display alag check hai.
5. Students ke liye Admin → Student verification mein exact Student account ID, professional year aur zaroorat par College ID save karein. Student apna ID Notifications → bell preferences se copy kar sakta hai. College ke liye sab students ko wohi code dein. Sirf verified record ko approve karein. Ranking privacy alag setting hai.
6. Recipients mein All verified students, Specific professional year ya Specific college choose karein. College code na dikhe to refresh karein. Har send ke liye title, message aur audience review karein. Temporary network error par wohi form retry karein taake duplicate delivery na ho. Successful message dobara bhejne ke liye naya compose session kholein.

Home announcement home screen ke liye hai. In-app notices app ke andar dikhte hain. OS notification panel ke liye Push notifications use karein. Android alerts off hon to bhi eligible account ki accepted messages server inbox se sync ho sakti hain. App sign-in aur resume par latest 100 messages check karti hai. Notification tap par purana message bhi server se verify hota hai.

## Google Sheets, Excel aur ChatGPT

1. Admin → Bulk Import se blank Excel download karein. Google Sheets mein nayi sheet ke liye Copy sheet header ko A1 mein paste karein. Copy ChatGPT prompt ko apne file names, subject, year, semester aur original links ke saath use karein. AI ko Drive folder ka access apne aap nahi milta.
2. Ek row mein ek file rakhein. Type mein Notes, Books, Slides, Special Books, MCQs, Past Papers ya Lectures select karein. Misal ke taur par 2nd Professional, Semester 1, Pharmacology, Books, ANS aur ANS textbook.pdf. Link mein usi file ka HTTPS share URL ya Drive file ID rakhein. Lectures ke liye YouTube use karein. Folder link ki jagah har file ka link chahiye. Student account se pehle access check karein.
3. Khali published cell true hai. false student UI mein item hide karta hai. Public library document mein private material mat rakhein. Drive sharing aur app visibility alag cheezein hain.
4. Header samet cells copy karke Paste copied rows use karein ya XLSX, CSV, TSV ya JSON upload karein. 2,000 rows tak preview mein type, subject, topic, invalid rows aur duplicates check karein. Sahi rows ko Import se confirm karein. Invalid rows skip hoti hain. Data Manager → Import history mein batch undo milta hai. Firestore document size limit par import error aa sakta hai.
5. Student sign-in par libraries subscribe hoti hain. Pehle saved list aur phir server ki confirmed list dikhayi jati hai. Internet lautne par updates phir aate hain. Section visibility, professional year aur published flag bhi check karein. Files apne source par rehti hain. PDF offline rakhne ke liye student Download use kare.

## Release se pehle technical checks

- Production use ke liye owner approval abhi baqi hai. Cloudflare Worker ka updated version, D1 binding aur per-account limit bindings verify karein. SEND_LIMIT 6 aur READ_LIMIT 90 requests per minute per Cloudflare location hain. Existing secret ko app ya repository mein kabhi copy na karein. Worker ke verified audience scan ki limit 3,000 membership records hai.
- Release ka PUSH_API_BASE approved HTTPS origin https://hyzen-onesignal-sender.harisaslam003.workers.dev hona chahiye. Is build mein empty config par send disabled hai. Android package, Firebase project, OneSignal app, FCM v1 credentials aur active subscription ka external ID Firebase UID ke saath match karein. Channel notepanda_updates nayi app startup par banta hai. Purane installed clients ke saath compatibility staging par check karein.
- Current Firestore rules ke saath hourly scoring fragment aur pw_import_history ki admin-only protection dono merge aur verify karein. Sirf fragment mein history restriction shamil nahi hai. Existing admin UID aur normal student permissions ko test karein.
- Firebase Play Integrity registration aur signing certificate verify karne ke baad ENABLE_APP_CHECK=true ke saath Android staging test karein. Metrics aur purane builds ki compatibility check karke enforcement enable karein. Firebase App Check enrollment Worker ki independent JWT checking se alag hai.
- Agar APK sideload hoti hai to Play Integrity verdict pehle zaroor verify karein. Production settings, real-device display, panel taps aur delivery abhi independently verify hona baqi hain. Is project mein iOS app target maujood nahi hai.
