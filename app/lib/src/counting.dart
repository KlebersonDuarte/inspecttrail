/// "1 item", "2 items".
String counted(int amount, String thing) =>
    '$amount $thing${amount == 1 ? '' : 's'}';
