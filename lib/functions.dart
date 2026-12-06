import 'package:bson/bson.dart';
import 'package:http/http.dart';

//const String apiEndpoint = "https://man-well-sharply.ngrok-free.app/graphene";
//const String apiEndpoint = "http://0.0.0.0:8080/graphene";
const String apiEndpoint = "http://rawware.duckdns.org:8080/graphene";

Future<bool> validCredentials({
  required String password,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "password": password,
    },
    "query": "validCredentials",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return parsedResponse["data"];
  }
}

Future<List<Map<String, dynamic>>> getContests() async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {},
    "query": "getContests",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return List<Map<String, dynamic>>.from(parsedResponse["data"]);
  }
}

Future<List<Map<String, dynamic>>> getUserEntries({
  required String contestUUID,
  required String callSign,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "contestUUID": contestUUID,
      "callSign": callSign,
    },
    "query": "getUserEntries",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return List<Map<String, dynamic>>.from(parsedResponse["data"]);
  }
}

Future<Map<String, dynamic>> fetchRecords({
  required String contestUUID,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "contestUUID": contestUUID,
    },
    "query": "fetchRecords",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return Map<String, dynamic>.from(parsedResponse["data"]);
  }
}

Future<String> updateAdminPassword({
  required String currentPassword,
  required String newPassword,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "currentPassword": currentPassword,
      "newPassword": newPassword,
    },
    "mutation": "updateAdminPassword",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return parsedResponse["data"];
  }
}

Future<String> addContest({
  required String password,
  required String contestName,
  required DateTime from,
  required DateTime to,
  required int toleranceInMinutes,
  required String rules,
  required String description,
  required Map<String, dynamic> rubric,
  required Map<String, dynamic> multipliers,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "password": password,
      "contestName": contestName,
      "from": from.toUtc().toIso8601String(),
      "to": to.toUtc().toIso8601String(),
      "toleranceInMinutes": toleranceInMinutes,
      "rules": rules,
      "description": description,
      "rubric": rubric,
      "multipliers": multipliers,
    },
    "mutation": "addContest",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return parsedResponse["data"];
  }
}

Future<String> updateContest({
  required String password,
  required String uuid,
  required String contestName,
  required DateTime from,
  required DateTime to,
  required int toleranceInMinutes,
  required String rules,
  required String description,
  required Map<String, dynamic> rubric,
  required Map<String, dynamic> multipliers,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "password": password,
      "uuid": uuid,
      "contestName": contestName,
      "from": from.toUtc().toIso8601String(),
      "to": to.toUtc().toIso8601String(),
      "toleranceInMinutes": toleranceInMinutes,
      "rules": rules,
      "description": description,
      "rubric": rubric,
      "multipliers": multipliers,
    },
    "mutation": "updateContest",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return parsedResponse["data"];
  }
}

Future<String> deleteContest({
  required String password,
  required String uuid,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "password": password,
      "uuid": uuid,
    },
    "mutation": "deleteContest",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return parsedResponse["data"];
  }
}

Future<String> importFiles({
  required String contestUUID,
  required String callSign,
  required String fileString,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "contestUUID": contestUUID,
      "callSign": callSign,
      "fileString": fileString,
    },
    "mutation": "importFiles",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return parsedResponse["data"];
  }
}

Future<String> createEntry({
  required String contestUUID,
  required String callSign,
  required Map<String, dynamic> newEntry,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "contestUUID": contestUUID,
      "callSign": callSign,
      "newEntry": newEntry,
    },
    "mutation": "createEntry",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
    return parsedResponse["data"];
  }
}

Future<String> modifyEntry({
  required String entryUUID,
  required String contestUUID,
  required Map<String, dynamic> updatedEntry,
}) async {
  Uri url = Uri.parse(apiEndpoint);

  Map<String, dynamic> requestBody = {
    "variables": {
      "entryUUID": entryUUID,
      "contestUUID": contestUUID,
      "updatedEntry": updatedEntry,
    },
    "mutation": "modifyEntry",
  };

  Response response = await post(
    url,
    body: BsonCodec.serialize(requestBody).byteList,
  );

  Map<String, dynamic> parsedResponse =
      BsonCodec.deserialize(BsonBinary.from(response.bodyBytes));

  if (parsedResponse["error"] != null) {
    throw parsedResponse["error"];
  } else {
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
      return "September";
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