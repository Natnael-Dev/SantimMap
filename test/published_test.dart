import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/sms_parser.dart';

/// Wordings that other open-source projects published as copies of real
/// messages; docs/BANKS.md names them. Every name, number, reference and amount
/// here is invented again. This project has not seen the messages itself.
final at = DateTime.utc(2026, 12, 24, 10);

Payment paid(Bank b, String s) {
  final r = parseSms(b, s, at);
  expect(r, isA<Payment>(), reason: '${b.name}: $s');
  return r as Payment;
}

void main() {
  const hibret = 'For further queries please call 995. United, We Prosper!';
  const boa = 'Link your Fayda: https://cs.bankofabyssinia.com/fayda_connect \nFor help, call 8397 (24/7 Toll-Free). Bank of Abyssinia.';
  const dashen = 'Dashen Bank - Always one step ahead!';
  const berhan = 'Berhan Stress Free Banking';
  final cases = <(Bank, String, bool, int, int, int?, String?)>[
    // Hibret
    (
      Bank.hibret,
      'Dear customer, Please be informed that ETB 250 Mobile Funds Transfer is made to your account 400000*******001 from Example P. ,Remarks - test . Available Balance : 1750.25 Current Balance : 1750.25  .$hibret',
      true,
      25000,
      0,
      175025,
      'Example P',
    ),
    (
      Bank.hibret,
      'Dear customer, Please be informed that ETB 5012 Outgoing Transfer To Tele-Birr Via Mobile is made from your account 400000*******001  . Available Balance : 1452.10 Current Balance : 1452.10  .$hibret',
      false,
      501200,
      0,
      145210,
      null,
    ),
    (
      Bank.hibret,
      'Dear customer, Please be informed that ETB -2027.6 Outgoing Instant Payment To Other Bank - (Ips) is made from your account 400000*******001  . Available Balance : 1458.90 Current Balance : 1458.90  .$hibret',
      false,
      202760,
      0,
      145890,
      null,
    ),
    (
      Bank.hibret,
      'Dear customer, your Mobile Topup transaction of 50 Birr to  2519******00 with Transaction Reference no 400TOPU000000001 Yimulu reference no R000000.0000.0000a1 has been successful.',
      false,
      5000,
      0,
      null,
      null,
    ),
    // M-PESA
    (
      Bank.mpesa,
      'ውድ ምሳሌ፣ የ1,200.00 ብር የሳፋሪኮም ጥቅል ለ2517******00 በ13/3/26 በ4:43 PM ላይ ገዝተዋል። የገንዘብ ዝውውር መለያ ቁጥር EXA0000001 ነው። የአገልግሎት ክፍያ 0.00 ብር ነው። አሁን ያለዎት የM-PESA ቀሪ ሒሳብ 169.00 ብር ነው።',
      false,
      120000,
      0,
      16900,
      null,
    ),
    (
      Bank.mpesa,
      'ውድ ምሳሌ፣ 1,000.00 ብር ከ 9000000 - Example Bank S.C-B2C በ 13/3/26 በ 4:43 PM ላይ ተቀብለዋል። የገንዘብ ዝውውር መለያ ቁጥር EXA0000002 ነው። የእርስዎ አሁን ያለው የM-PESA ቀሪ ሒሳብ 1,369.00 ብር ነው።',
      true,
      100000,
      0,
      136900,
      null,
    ),
    // CBE Birr
    (
      Bank.cbeBirr,
      'Dear example, your CBE Birr account has been credited with 200.00Br. on 24/05/26 14:14,Txn ID EXA0000004. Your balance is 204.60Br. Thank you!',
      true,
      20000,
      0,
      20460,
      null,
    ),
    (
      Bank.cbeBirr,
      'Dear example, you have withdrawn 200.00Br. from CBE ATM on 24/05/26 14:21,Txn ID EXA0000005. You have paid 0.15Br. for 5% Disaster Risk Response Fund & 15% Tax and Services Charge 0.70Br.. Your CBE Birr account balance is 3.75Br.Thank You!',
      false,
      20000,
      85,
      375,
      null,
    ),
    (
      Bank.cbeBirr,
      'Dear example, you have successfully transferred 5,100.00Br. to 1000000000001-EXAMPLE PERSON on 21-05-2026 09:04:50.Txn ID EXA0000006,FT00000EXA01.Your CBEBirr account balance is 107.50Br.Thank You for Choosing CBE Birr !',
      false,
      510000,
      0,
      10750,
      'EXAMPLE PERSON',
    ),
    (
      Bank.cbeBirr,
      'Dear EXAMPLE, you received 600.00Br. from 251900000000 - example person on 10/07/25 19:21,Txn ID EXA0000008.Your CBE Birr account balance is 621.80Br. Thank you!',
      true,
      60000,
      0,
      62180,
      'example person',
    ),
    (
      Bank.cbeBirr,
      'Dear EXAMPLE, You have made 1,000.00 Br. transfer to EXAMPLE PERSON by Account Number 1000000000001 - Commercial Bank of Ethiopia on 12/05/26 10:00. Charge 5.00Br. Tax 0.75Br.',
      false,
      100000,
      575,
      null,
      'EXAMPLE PERSON',
    ),
    (
      Bank.cbeBirr,
      'Kabajamoo maamilaa, gaafa 06/11/26 14:57, lakkoofsa nagahee EXA0000011tiin qarshii 200.00Br., 000005 - ATM irraa baastaniirtu. Hafteen herreega CBE Birr keessanii 348.80Br. dha. Galatoomaa!',
      false,
      20000,
      0,
      34880,
      null,
    ),
    (
      Bank.cbeBirr,
      'Kabajamoo maamilaa, gaafa 12/11/26 08:51, lakkoofsa nagahee EXA0000012 tiin qarshiin 5,000.00Br. herreega CBE Birr tti galeera. Hafteen herreega keessanii 5,348.80Br. dha. Galatoomaa!',
      true,
      500000,
      0,
      534880,
      null,
    ),
    // Abyssinia
    (
      Bank.boa,
      'Dear Example, your account 1*****01 was credited with ETB 400.00 by  Example Person Name . Available Balance: ETB 658.60.\nReceipt: https://cs.bankofabyssinia.com/slip/?trx=FT00000EXA0100001\n$boa',
      true,
      40000,
      0,
      65860,
      'Example Person Name',
    ),
    (
      Bank.boa,
      'Dear Example, your account 1*****01 was debited with ETB 402.30. Available Balance: ETB 256.30.\nReceipt: https://cs.bankofabyssinia.com/slip/?trx=FT00000EXA0200001\n$boa',
      false,
      40230,
      0,
      25630,
      null,
    ),
    for (final (by, party) in [('EXAMPLE PERSON NAME', 'EXAMPLE PERSON NAME'), ('', null)])
      (
        Bank.boa,
        'Dear Example, your account 9*****01 has been credited with ETB 350.00 on 27/04/2024 by BDR0EXAM01 for a transfer made by $by through Branch Transfer with transfer description Transfer-TRANSFER. The available balance in the account is ETB 510.40. Use our SWIFT, ABYSETAA.',
        true,
        35000,
        0,
        51040,
        party,
      ),
    (
      Bank.boa,
      'Dear Customer, A/C No. 1*****01 has been credited By with ETB 50.00 on 26/09/2022 @EXAMPLE BRANCH. Info: Cash Deposit-EXAMPLE PERSON. Avail. bal: ETB 60.00.',
      true,
      5000,
      0,
      6000,
      null,
    ),
    // Dashen
    (
      Bank.dashen,
      "Dear Customer, EXAMPLE TRADING PLC has transferred ETB 65,565.20 as check payment to your account '0100******001' on 09/10/2026 at 03:39:35 PM. Your current balance is ETB 71,754.50.\n$dashen",
      true,
      6556520,
      0,
      7175450,
      'EXAMPLE TRADING PLC',
    ),
    (
      Bank.dashen,
      "Dear Customer, EXAMPLE PERSON NAME has debited ETB 24,000.00 as check payment from your account '0100******001' on 13/02/2024. Your current balance is ETB 263,890.00.\n$dashen",
      false,
      2400000,
      0,
      26389000,
      null,
    ),
    (Bank.dashen, "Dear Customer, your account '0100******001' is debited with ETB .90 on 07/07/2025. Your current balance is ETB 1,460.90.\n$dashen", false, 90, 0, 146090, null),
    (
      Bank.dashen,
      'Dear EXAMPLE NAME, You have received ETB 10.00 from Example Person on 2026-11-28 at 05:11:27 with transaction reference: 100EXAM00000001l. Your current balance is ETB 102.50.\nDownload receipt: = https://receipts.dashenbanksc.com/receipt/100EXAM00000001l.',
      true,
      1000,
      0,
      10250,
      'Example Person',
    ),
    // Berhan
    (Bank.berhan, 'Dear EXAMPLE PERSON; A/C No. *********0001 has been debited 2000 on 2026-05-02 Ref. APPM0EXA001. Bal. ETB3,024.80. $berhan!', false, 200000, 0, 302480, null),
    (Bank.berhan, 'Dear EXAMPLE PERSON; A/C No. *********0001 has been debited ETB100.00 on 21-03-2026 Ref. APPM0EXA002. Bal. ETB79.90. $berhan!', false, 10000, 0, 7990, null),
    (
      Bank.berhan,
      'Dear Example, A/C No. 100000XXXXX01 has been credited ETB 16,000 on 26-Jun-2026. Reference is 10000000000000000001. Balance is ETB 31,882.10. Rtrgs From [ Awinetaa ], Ref [ . $berhan',
      true,
      1600000,
      0,
      3188210,
      null,
    ),
    (
      Bank.berhan,
      'Dear Example, You have transferred ETB 800 from your account 100XXXXXXX001 to TeleBirr number 251900000000. Reference No. is: EXAMPLEAZC1. 08-Aug-2026 19:18:03 Through Android.',
      false,
      80000,
      0,
      null,
      'TeleBirr number 251900000000',
    ),
    // Nib and Enat
    (
      Bank.nib,
      'Dear Customer your Account ****0001 has been Credited with ETB  50.00 Ref: TT00000EXA2Z. Your Current Balance is ETB 60.00. Thank you for Banking with NIB!',
      true,
      5000,
      0,
      6000,
      null,
    ),
    (
      Bank.enat,
      'Dear Customer, Your account 0000**00000001 has been credited with 7,500.00 ETB. Your current balance is 15,090.60 ETB. 2026-11-10  10:47:09 Man Ende Enat!',
      true,
      750000,
      0,
      1509060,
      null,
    ),
    // ZamZam: only the start of the message was published.
    (Bank.zamzam, 'Dear Example, your account 1****0001 has been credited with ETB 500.00', true, 50000, 0, null, null),
    (Bank.zamzam, 'Dear Example, your account 1****0001 has been successfully debited with ETB 500.00', false, 50000, 0, null, null),
    (Bank.zamzam, 'Dear Example ETB 500.00 is debited from your 1****0001', false, 50000, 0, null, null),
    // Awash
    (
      Bank.awash,
      'Dear Customer,  School fees payment of 4,200.00 ETB charge- 2.00 VAT 0.30 EDRRF 0.10 ETB to EXAMPLE SCHOOL for 3300000002 - Student Name on 2026-10-09 20:44:46. Ref 260000000000001.  Receipt  Link: https://awashpay.awashbank.com:8225/-EXAMPLE002-EXA002.\nEarned ProCoins: 20. ProCoin Balance: 45.00.',
      false,
      420000,
      240,
      null,
      'EXAMPLE SCHOOL',
    ),
    (Bank.awash, 'Dear Customer, Your payment of 120.00 ETB to EXAMPLE SHOP on 2026-01-01 has been successful.', false, 12000, 0, null, 'EXAMPLE SHOP'),
    (
      Bank.awash,
      'Dear Customer, your Account 013200******01 has been Debited with ETB -2930.75 on 2025-07-19 13:19:59. Your balance now is ETB 370.70. For any complaint or enquiry, please call 8980.',
      false,
      293075,
      0,
      37070,
      null,
    ),
    (
      Bank.awash,
      'Dear Customer, You have sent ETB 1,400 To (0134000000000) - EXAMPLE PERSON G/NAME by Transaction ID: 260100000000000 charge- 1.00 VAT- 0.15 Date 2026-01-12 22:18:07 . Your Available Balance is 257.70. You have earned 3 ProCoins and your total ProCoin Balance is 83.00.\n\nAlert: Awash Bank will never ask for your PIN, password, or OTP.',
      false,
      140000,
      115,
      25770,
      'EXAMPLE PERSON G/NAME',
    ),
    (
      Bank.awash,
      'Dear Customer; Telebirr Transfer of 50.00 ETB to Example Person Name  - 251900000000 from 01320000000001/BANK,  Reason- hi, Charge 5.00 VAT: 0.75 EDRRF 0.25 ETB. Your Balance is  ETB 668.00 . Contact Center 8980.',
      false,
      5000,
      600,
      66800,
      'Example Person Name',
    ),
    (Bank.awash, 'Dear EXAMPLE PERSON NAME, you have received 50.00 from Awash Bank-EXAMPLE OTHER.Thank You! Awash Bank.', true, 5000, 0, null, 'Awash Bank-EXAMPLE OTHER'),
    (
      Bank.awash,
      'Dear Customer, Your Account 01320******001 has been credited with 9,500.00 ETB on 2025-10-09 07:07:17 PM by IPS from Commercial Bank of Ethiopia For any complaint or enquiry, please call 8980. Thank You. Awash Bank',
      true,
      950000,
      0,
      null,
      'Commercial Bank of Ethiopia',
    ),
    // CBE
    (
      Bank.cbe,
      'Dear Example A debit transaction of ETB 100.0. has occurred on your account 1********0001. Service charge of ETB 10.00 and VAT(15%) of ETB1.50 and Disaster Recovery(5%) of 0.50 with total of ETB112.00 .Your current balance is ETB835.20.',
      false,
      10000,
      1200,
      83520,
      null,
    ),
    (
      Bank.cbe,
      'Dear Example Person, an ATM withdrawal of ETB1500.00 was made from your account 1********0001. Service charge of ETB 5.25 and VAT(15%) of ETB0.79 and Disaster Recovery(5%) of 0.26 with total of ETB1506.30 .Your current balance is ETB903.50.',
      false,
      150000,
      630,
      90350,
      null,
    ),
    // Telebirr
    (
      Bank.telebirr,
      'Dear Example You have repaid 0.34 ETB, for your Example_30_Days contract. Your current unpaid credit amount is 1,230.90 ETB. Thank you for using telebirr Ethio telecom',
      false,
      34,
      0,
      null,
      null,
    ),
  ];
  for (final (i, (b, s, isIn, amount, fee, balance, party)) in cases.indexed) {
    test('${b.name}, published wording ${i + 1}', () {
      final p = paid(b, s);
      expect((p.isIn, p.amount, p.fee, p.balance, p.party), (isIn, amount, fee, balance, party), reason: s);
    });
  }

  test('a charge under another name is counted once', () {
    final p = paid(
      Bank.cbe,
      'You have transfered ETB 600.00 to Example Other on 03/04/2026 at 10:00:00 from your account 1*****0001. Your account has been debited with a S.charge of ETB 0.50 and VAT(15%) of ETB0.08 and Disaster Fund (5%) of ETB0.03, with a total of ETB 600.61. Your Current Balance is ETB 78,471.80.',
    );
    expect((p.fee, p.recovery, p.warning), (61, 3, null));
  });

  test('the transaction number is the reference', () {
    String? ref(Bank b, String s) => paid(b, s).ref;
    expect(
      ref(Bank.telebirr, 'You have paid ETB 40.00 to 5000 - Example Parking; with Payment reference number PT600000 on 24/05/2026 21:54:06. Your transaction number is EXA0000026'),
      'EXA0000026',
    );
    expect(ref(Bank.mpesa, 'ውድ ምሳሌ፣ 1,000.00 ብር ከ ምሳሌ ተቀብለዋል። የገንዘብ ዝውውር መለያ ቁጥር EXA0000002 ነው።'), 'EXA0000002');
    expect(ref(Bank.cbeBirr, 'gaafa 06/11/26 14:57, lakkoofsa nagahee EXA0000011tiin qarshii 200.00Br., 000005 - ATM irraa baastaniirtu.'), 'EXA0000011');
  });

  test('left to the person', () {
    for (final (b, s, why) in [
      // The money arrived at the other bank, which sends its own message.
      (Bank.awash, 'Dear EXAMPLE PERSON, EXAMPLE OTHER  has transferred 5000.00 birr to your ABYSSINIA account from Awash Bank. Thank you.', 'direction'),
      // Out of the saving is into the wallet.
      (
        Bank.telebirr,
        'Dear Example You have successfully Withdraw ETB 50.00 from your saving account on 16/03/2024 16:05:10. Your transaction number is EXA0000025. Your e-money account balance is ETB 76.30.',
        'direction',
      ),
      (
        Bank.telebirr,
        'Dear Example, Your outstanding credit amount has been partially paid successfully.  The paid amount is ETB 3,000.00, your monthly outstanding amount is ETB 5,912.10',
        'direction',
      ),
      (Bank.cbe, 'Dear Example Person, ETB 420.00 is paid on 07 Sep, 2026 for Loan Id 20000. CBE Fast Loan.', 'direction'),
      (
        Bank.cbe,
        'Congratulations, Dear Example Person. Your loan of ETB 400.00 for 30 days has been disbursed successfully. Please repay ETB 460.00 by 03 Oct, 2026. CBE Fast Loan.',
        'loan',
      ),
      (
        Bank.cbeBirr,
        'Dear User, reversal of transaction EXA0000010 has been successfully completed on 08/12/25  at 8:51 AM and 200.00Br. is credited to your account. Your CBE Birr  balance is 207.80Br.',
        'reversed',
      ),
      (Bank.mpesa, 'እንኳን ደስ አለዎት፣ በM-PESA በኩል ስለከፈሉ 110.00 ብር ተመላሽ ገንዘብ ተቀብለዋል።', 'reversed'),
    ]) {
      final r = parseSms(b, s, at);
      expect(r, isA<Unclear>(), reason: s);
      expect((r as Unclear).reason, why, reason: s);
    }
  });

  test('not payments', () {
    for (final (b, s) in [
      (Bank.hibret, 'Dear customer, Example P. have recharged your prepaid mobile for amount of 50 Birr. Yimulu Reference No is R000000.0000.0000a1'),
      (Bank.hibret, 'Dear Customer,  Account No : 4000************01 Account Name : EXAMPLE P.  is  Available Balance ETB 419.30 Current Balance   ETB 419.30  Hibir Mobile'),
      (Bank.mpesa, 'ይቅርታ፣ በM-PESA ሂሳብዎ ውስጥ የ100.00 ብር ጥቅል ለመግዛት የሚያስችል በቂ ሒሳብ የለዎትም። እባክዎ ከመረጡት ባንክ  ገንዘብ ያስተላልፉ እና እንደገና ይሞክሩ። አሁን ያልዎት የM-PESA ቀሪ ሂሳብ 0.00 ብር።'),
      (
        Bank.cbeBirr,
        'Dear Customer, as per your request for CBE Birr ATM cash out voucher, the voucher number is 00000, Amount 200.00Br.. The voucher will expire after 24 Hr at 25/05/26 14:13.',
      ),
      (Bank.boa, 'Dear Customer, ETB 450.00 is Locked From Your Account Number 1*****01 Due to POS TRANSACTION at EXAMPLE SUPERMARKET. Your Available Balance is ETB 1,200.00'),
      (Bank.boa, 'ለግል ፍላጎትዎ እስከ 100,000 ብር ይበደሩ!  ውድ ምሳሌ ፣ የአቢሲንያ  ሞባይል ባንኪንግ ተጠቃሚ ስለሆኑ እያመሰገንን፤ እስከ 100,000 ብር ድረስ ይበደሩ፡፡'),
      (Bank.cbe, 'Dear Example Person, your payment request of ETB 115.0 is pending. Please await approval from the payer.'),
      (Bank.telebirr, 'Dear Example, Your outstanding credit balance of ETB 1235.10 is 5 days overdue. Please pay promptly to keep your credit limit'),
      (Bank.awash, 'Dear Customer, your payment of 500.00 ETB to EXAMPLE SCHOOL is due on 2026-10-09.'),
    ]) {
      expect(parseSms(b, s, at), isA<Ignored>(), reason: s);
    }
  });

  test('sender names shown by these projects', () {
    const seen = {
      'HibretBank': Bank.hibret,
      'CBEBirr': Bank.cbeBirr,
      'DashenBank': Bank.dashen,
      'Berhan Bank': Bank.berhan,
      'MPESA': Bank.mpesa,
      'BOA': Bank.boa,
      'NIB': Bank.nib,
      'Enat': Bank.enat,
      'ZamZam Bank': Bank.zamzam,
    };
    seen.forEach((name, bank) => expect(bankForSender(name), bank, reason: name));
  });
}
