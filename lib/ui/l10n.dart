/// English and Amharic text. The Amharic is a draft until a fluent reader approves it.
library;

const _s = <String, (String, String)>{
  'home': ('Rent', 'ኪራይ'), 'food': ('Food', 'ምግብ'), 'family': ('Family', 'ቤተሰብ'), 'shopping': ('Shopping', 'ግዢ'), 'phone': ('Phone', 'ስልክ'),
  'transport': ('Transport', 'ትራንስፖርት'), 'health': ('Health', 'ጤና'), 'other': ('Other', 'ሌላ'), 'transfer': ('Own transfer', 'የራስ ዝውውር'),
  'salary': ('Salary', 'ደመወዝ'), 'business': ('Business', 'ንግድ'), 'gift': ('Gift', 'ስጦታ'), 'otherIn': ('Other', 'ሌላ'), 'unsorted': ('Not sorted', 'ያልተመደበ'),
  'Home': ('Home', 'መነሻ'), 'Activity': ('Activity', 'ዝርዝር'), 'Budget': ('Budget', 'በጀት'), 'Add': ('Add', 'ጨምር'), 'Settings': ('Settings', 'ቅንብሮች'),
  'birr': ('birr', 'ብር'), 'allMoney': ('All my money', 'ጠቅላላ ገንዘቤ'), 'have': ('You have', 'ያለዎት'), 'cash': ('Cash', 'ጥሬ ገንዘብ'),
  'in': ('In', 'ገቢ'), 'out': ('Out', 'ወጪ'), 'all': ('All', 'ሁሉም'), 'left': ('Left', 'ቀሪ'), 'over': ('Over', 'አልፏል'), 'perDay': ('To spend per day', 'በቀን የሚወጣ'),
  'today': ('Today', 'ዛሬ'), 'yesterday': ('Yesterday', 'ትናንት'), 'charges': ('Bank charges', 'የባንክ ክፍያ'),
  'toSort': ('to sort', 'ለመመደብ'), 'toCheck': ('to check', 'ለማረጋገጥ'), 'search': ('Search payments', 'ክፍያ ይፈልጉ'), 'undo': ('Undo', 'መልስ'), 'saved': ('Saved', 'ተቀምጧል'),
  'done': ('Done', 'ጨርስ'), 'back': ('Back', 'ተመለስ'), 'cancel': ('Cancel', 'ተው'), 'save': ('Save', 'አስቀምጥ'), 'del': ('Delete', 'ሰርዝ'), 'delSure': ('Tap again to delete', 'ለመሰረዝ ደግመው ይንኩ'),
  'message': ('From this message', 'ከዚህ መልእክት'), 'account': ('Account', 'ሂሳብ'), 'amount': ('Amount', 'መጠን'), 'service': ('Service charge', 'የአገልግሎት ክፍያ'), 'vat': ('VAT', 'ተ.እ.ታ'),
  'recovery': ('Disaster recovery', 'የአደጋ መልሶ ማቋቋሚያ'), 'total': ('Total', 'ጠቅላላ'), 'after': ('Balance after', 'ከዚያ በኋላ ቀሪ'), 'ref': ('Reference', 'መለያ ቁጥር'), 'receipt': ('Open bank receipt', 'የባንክ ደረሰኝ ክፈት'),
  'what': ('What was it for?', 'ለምን ነበር?'), 'fromWhat': ('Where did it come from?', 'ከየት የመጣ ነው?'), 'always': ('Always for', 'ሁልጊዜ ለ'), 'name': ('Name', 'ስም'), 'noName': ('No name', 'ስም የለም'),
  'none': ('No payments yet', 'እስካሁን ክፍያ የለም'), 'noneHelp': ('Your next bank message will show here. You can also add a payment by hand.', 'ቀጣዩ የባንክ መልእክት እዚህ ይታያል። በእጅ መጨመርም ይችላሉ።'),
  'nothing': ('Nothing found', 'ምንም አልተገኘም'), 'nothingToday': ('Nothing yet today', 'ዛሬ እስካሁን ምንም የለም'), 'allSorted': ('Everything is sorted', 'ሁሉም ተመድቧል'), 'allChecked': ('Nothing to check', 'የሚረጋገጥ የለም'),
  'limit': ('Monthly limit', 'የወር ገደብ'), 'setLimit': ('Set a monthly limit', 'የወር ገደብ ያስቀምጡ'), 'limitHelp': ('Then you will see how much you can spend each day.', 'ከዚያ በቀን ምን ያህል ማውጣት እንደሚችሉ ያያሉ።'),
  'noLimit': ('No limit', 'ገደብ የለም'), 'removeLimit': ('Remove limit', 'ገደቡን አንሳ'), 'capFor': ('Limit for', 'ገደብ ለ'), 'perDayHelp': ('Never more than you hold.', 'ካለዎት በላይ አይሆንም።'),
  'welcome': ('Bank messages in. Clear receipts out.', 'የባንክ መልእክት ገብቶ ግልጽ ደረሰኝ ይወጣል።'), 'private': ('Your messages never leave this phone. The app has no internet access.', 'መልእክቶችዎ ከዚህ ስልክ አይወጡም። መተግበሪያው ኢንተርኔት አይጠቀምም።'),
  'allow': ('Read my bank messages', 'የባንክ መልእክቶቼን አንብብ'), 'byHand': ('I will add payments by hand', 'በእጄ እጨምራለሁ'), 'example': ('Example', 'ምሳሌ'), 'market': ('Shola market', 'ሾላ ገበያ'), 'ride': ('Ride', 'ታክሲ'),
  'reads': ('It reads only CBE, Telebirr and Awash messages.', 'የሚያነበው የንግድ ባንክ፣ ቴሌብር እና አዋሽ መልእክቶችን ብቻ ነው።'),
  'smsOff': ('Messages are not being read', 'መልእክቶች እየተነበቡ አይደለም'), 'turnOn': ('Turn on', 'አብራ'), 'denied': ('Android blocked this. Allow SMS for SantimMap in the phone settings.', 'አንድሮይድ ከልክሏል። በስልኩ ቅንብሮች ውስጥ ኤስኤምኤስ ይፍቀዱ።'), 'openSettings': ('Open phone settings', 'የስልክ ቅንብሮችን ክፈት'),
  'reading': ('Reading messages', 'መልእክቶች እየተነበቡ ነው'), 'Accounts': ('Accounts', 'ሂሳቦች'), 'cashHave': ('Cash you have now', 'አሁን ያለዎት ጥሬ ገንዘብ'), 'change': ('Change', 'ቀይር'),
  'Where': ('Where it went', 'የት ሄደ'), 'People': ('People', 'ሰዎች'), 'Check': ('Needs a check', 'ማረጋገጫ የሚፈልጉ'), 'thisMonth': ('This month', 'ይህ ወር'), 'months': ('Last six months', 'ያለፉት ስድስት ወራት'),
  'transferNote': ('Moves between your own accounts are not counted.', 'በራስዎ ሂሳቦች መካከል ያሉ ዝውውሮች አይቆጠሩም።'),
  'peopleHelp': ('Keep track of money you lent or borrowed.', 'ያበደሩትን ወይም የተበደሩትን ገንዘብ ይከታተሉ።'), 'owesMe': ('Owes me', 'የሚከፍለኝ'), 'iOwe': ('I owe', 'የምከፍለው'), 'even': ('Settled', 'ተዘግቷል'), 'settle': ('Mark as settled', 'ተከፍሏል በል'), 'person': ('Person', 'ሰው'), 'note': ('Note', 'ማስታወሻ'), 'addDebt': ('Add a loan', 'ብድር ጨምር'),
  'r_direction': ('The message does not say clearly if money came in or went out.', 'ገንዘቡ ገቢ ይሁን ወጪ መልእክቱ በግልጽ አይናገርም።'), 'r_amount': ('The amount is not clear.', 'መጠኑ ግልጽ አይደለም።'), 'r_reversed': ('This may be a reversed or refunded payment.', 'ይህ የተመለሰ ክፍያ ሊሆን ይችላል።'),
  'r_failed': ('This payment may have failed.', 'ይህ ክፍያ ሳይሳካ ቀርቶ ሊሆን ይችላል።'), 'r_sameRef': ('Another payment has the same reference but a different amount.', 'ሌላ ክፍያ ተመሳሳይ መለያ ቁጥር ግን የተለየ መጠን አለው።'),
  'isIn': ('Money came in', 'ገንዘብ ገብቷል'), 'isOut': ('Money went out', 'ገንዘብ ወጥቷል'), 'notPay': ('Not a payment', 'ክፍያ አይደለም'), 'newLayout': ('This message has a new layout. Is this right?', 'ይህ መልእክት አዲስ አቀማመጥ አለው። ይህ ትክክል ነው?'),
  'w_total': ('The bank total does not match the amount and charges. Is this right?', 'የባንኩ ድምር ከመጠኑና ክፍያው ጋር አይገጥምም። ይህ ትክክል ነው?'), 'w_fee': ('The charges are not clear. Is this right?', 'ክፍያዎቹ ግልጽ አይደሉም። ይህ ትክክል ነው?'), 'w_balance': ('The balance could not be read. Is this right?', 'ቀሪ ሂሳቡ አልተነበበም። ይህ ትክክል ነው?'),
  'right': ('Yes, right', 'አዎ፣ ትክክል'), 'wrong': ('Correct it', 'አስተካክል'), 'gap': ('The balance moved, but no message explains it.', 'ቀሪ ሂሳቡ ተቀይሯል፣ ግን የሚያብራራ መልእክት የለም።'), 'addIt': ('Add it', 'ጨምር'), 'skip': ('Ignore', 'እለፍ'),
  'pair': ('Is this your own money moving between accounts?', 'ይህ በራስዎ ሂሳቦች መካከል የተዘዋወረ ነው?'), 'yes': ('Yes', 'አዎ'), 'no': ('No', 'አይ'),
  'language': ('Language', 'ቋንቋ'), 'calendar': ('Calendar', 'የቀን መቁጠሪያ'), 'greg': ('Gregorian', 'የጎርጎርዮስ'), 'eth': ('Ethiopian', 'የኢትዮጵያ'), 'theme': ('Theme', 'ገጽታ'), 'system': ('Phone', 'ስልኩ'), 'light': ('Light', 'ብሩህ'), 'dark': ('Dark', 'ጨለማ'),
  'readSms': ('Read bank messages', 'የባንክ መልእክቶችን አንብብ'), 'readOld': ('Read older messages', 'የቆዩ መልእክቶችን አንብብ'), 'notify': ('Tell me about new payments', 'አዲስ ክፍያ ሲኖር አሳውቀኝ'), 'hide': ('Hide amounts', 'መጠኖችን ደብቅ'), 'show': ('Show amounts', 'መጠኖችን አሳይ'),
  'lock': ('Lock with the phone PIN or fingerprint', 'በስልኩ ፒን ወይም አሻራ ቆልፍ'), 'noLock': ('Set a screen lock on your phone first.', 'በመጀመሪያ ስልክዎ ላይ የስክሪን መቆለፊያ ያዘጋጁ።'), 'unlock': ('Unlock SantimMap', 'SantimMapን ክፈት'),
  'Banks': ('Banks', 'ባንኮች'), 'banksHelp': ('Only these senders are read. If your bank uses another name, add it.', 'የሚነበቡት እነዚህ ላኪዎች ብቻ ናቸው። ባንክዎ ሌላ ስም ከተጠቀመ ይጨምሩት።'), 'addSender': ('Add a sender name', 'የላኪ ስም ጨምር'), 'whichBank': ('Which bank is it?', 'የትኛው ባንክ ነው?'),
  'Categories': ('Categories', 'ምድቦች'), 'addCat': ('Add a category', 'ምድብ ጨምር'), 'builtIn': ('Built in', 'የነበረ'), 'data': ('Your data', 'የእርስዎ መረጃ'), 'backup': ('Save an encrypted backup', 'የተመሰጠረ ቅጂ አስቀምጥ'), 'restore': ('Restore a backup', 'ቅጂ መልስ'),
  'csv': ('Export a spreadsheet (CSV)', 'የተመን ሉህ (CSV) ላክ'), 'csvWarn': ('Anyone who gets this file can read it.', 'ፋይሉን ያገኘ ሁሉ ሊያነበው ይችላል።'), 'wipe': ('Delete everything', 'ሁሉንም ሰርዝ'), 'wipeWarn': ('This removes all payments, limits and settings from the app. Your SMS messages stay.', 'ሁሉንም ክፍያዎች፣ ገደቦችና ቅንብሮች ያጠፋል። ኤስኤምኤሶችዎ ይቀራሉ።'),
  'password': ('Password', 'የይለፍ ቃል'), 'again': ('Same password again', 'የይለፍ ቃሉን ደግመው'), 'passHelp': ('At least 8 characters. Nobody can recover it for you.', 'ቢያንስ 8 ፊደላት። ከጠፋ ማንም ሊመልሰው አይችልም።'), 'passDiffer': ('The passwords are not the same.', 'የይለፍ ቃሎቹ አይመሳሰሉም።'),
  'restoreWarn': ('This replaces everything now in the app.', 'አሁን በመተግበሪያው ያለውን ሁሉ ይተካል።'), 'badPass': ('Wrong password, or the file is damaged.', 'የይለፍ ቃሉ ልክ አይደለም ወይም ፋይሉ ተበላሽቷል።'), 'badFile': ('This is not a SantimMap backup.', 'ይህ የSantimMap ቅጂ አይደለም።'), 'fileSaved': ('File saved', 'ፋይሉ ተቀምጧል'), 'restored': ('Backup restored', 'ቅጂው ተመልሷል'), 'failed': ('That did not work. Nothing was changed.', 'አልተሳካም። ምንም አልተቀየረም።'),
  'continue': ('Continue', 'ቀጥል'), 'licences': ('Licences', 'ፈቃዶች'), 'about': ('Open source, under the MIT licence.', 'ክፍት ምንጭ፣ በMIT ፈቃድ።'), 'tapCap': ('Tap a category to set its limit', 'ገደብ ለማስቀመጥ ምድቡን ይንኩ'),
  'spentNew': ('Money out', 'ወጪ'), 'gotNew': ('Money in', 'ገቢ'), 'when': ('When', 'መቼ'), 'optional': ('Name (optional)', 'ስም (ካስፈለገ)'), 'more': ('More', 'ተጨማሪ'),
};

String tr(String key, bool am) {
  final v = _s[key];
  return v == null ? key : (am ? v.$2 : v.$1);
}
