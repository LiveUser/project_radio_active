import 'package:bson/bson.dart';
import 'package:http/http.dart';

const String apiEndpoint = "http://0.0.0.0:8080/graphene";

Future<bool> validCredentials({
  required String password,
})async{
  Uri url = Uri.parse(apiEndpoint);
  Map<String,dynamic> requestBody = {
    "variables": {
      "password": password,
    },
    "query": "validCredentials",
  };
  Response response = await post(url,body: BsonCodec.serialize(requestBody).byteList);
  Map<String,dynamic> parsedResponse = BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));
  print(parsedResponse);
  if(parsedResponse["error"] != null){
    throw parsedResponse["error"];
  }else{
    return parsedResponse["data"];
  }
}
String humanizeMonth(int month){
  switch (month) {
    case 1:
      return "January";
    case 2:
      return "February";
    case 3:
      return "March";
    case 4:
      return "April";
    case 5:
      return "May";
    case 6:
      return "June";
    case 7:
      return "July";
    case 8:
      return "August";
    case 9:
      return "Septemeber";
    case 10:
      return "October";
    case 11:
      return "November";
    case 12:
      return "December";
    default:
      return "Invalid";
  }
}