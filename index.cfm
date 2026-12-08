<cfsetting showdebugoutput="false">

<cffunction name="configValue" returntype="any" output="false">
	<cfargument name="config" type="struct" required="true">
	<cfargument name="key" type="string" required="true">
	<cfargument name="defaultValue" type="any" required="false" default="">
	<cfif structKeyExists(arguments.config, arguments.key) AND NOT isNull(arguments.config[arguments.key])>
		<cfreturn arguments.config[arguments.key]>
	</cfif>
	<cfreturn arguments.defaultValue>
</cffunction>

<cfset configPath = expandPath("./config/wallet.json")>
<cfif NOT fileExists(configPath)>
	<cfheader statuscode="500" statustext="Configuration required">
	<cfheader name="Cache-Control" value="no-store">
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>{"success":false,"errorMessage":"Copy config/wallet.example.json to config/wallet.json before issuing a pass."}</cfoutput>
	<cfabort>
</cfif>

<cfset config = deserializeJSON(fileRead(configPath, "utf-8"))>
<cfset wallet = new src.WalletPassService(
	issuerId = toString(configValue(config, "issuerId", "")),
	serviceAccountJsonPath = toString(configValue(config, "serviceAccountJsonPath", "")),
	opensslPath = toString(configValue(config, "opensslPath", "openssl")),
	wwdrCertPath = toString(configValue(config, "wwdrCertPath", "")),
	signerCertPath = toString(configValue(config, "signerCertPath", "")),
	signerKeyPath = toString(configValue(config, "signerKeyPath", "")),
	signerKeyPassword = toString(configValue(config, "signerKeyPassword", "")),
	outputDirectory = toString(configValue(config, "outputDirectory", "")),
	hexBackgroundColor = toString(configValue(config, "hexBackgroundColor", ""))
)>

<cfset serial = "HL-10001">
<cfset eventName = "Harborline Sessions">
<cfset venue = "Pier 48">
<cfset holder = "Guest">
<cfset eventDate = "18 Jun 2026">
<cfset relevantDate = "2026-06-18T19:30:00-07:00">
<cfif structKeyExists(url, "serial") AND len(trim(url.serial))>
	<cfset serial = trim(url.serial)>
</cfif>
<cfif structKeyExists(url, "event") AND len(trim(url.event))>
	<cfset eventName = trim(url.event)>
</cfif>
<cfif structKeyExists(url, "venue") AND len(trim(url.venue))>
	<cfset venue = trim(url.venue)>
</cfif>
<cfif structKeyExists(url, "holder") AND len(trim(url.holder))>
	<cfset holder = trim(url.holder)>
</cfif>
<cfif structKeyExists(url, "date") AND len(trim(url.date))>
	<cfset eventDate = trim(url.date)>
</cfif>
<cfif structKeyExists(url, "relevantDate") AND len(trim(url.relevantDate))>
	<cfset relevantDate = trim(url.relevantDate)>
</cfif>

<cfset passInput = {
	"passTypeIdentifier" = toString(configValue(config, "passTypeIdentifier", "")),
	"teamIdentifier" = toString(configValue(config, "teamIdentifier", "")),
	"organizationName" = toString(configValue(config, "organizationName", "")),
	"serialNumber" = serial,
	"description" = eventName & " ticket",
	"eventName" = eventName,
	"venue" = venue,
	"eventDate" = eventDate,
	"relevantDate" = relevantDate,
	"holder" = holder,
	"barcodeMessage" = serial,
	"latitude" = "37.7756",
	"longitude" = "-122.3913",
	"relevantText" = venue,
	"webServiceURL" = toString(configValue(config, "webServiceURL", "")),
	"authenticationToken" = toString(configValue(config, "authenticationToken", ""))
}>

<cfset eventPass = wallet.buildEventTicket(passInput)>
<cfset workDirectory = expandPath("./passes/work/" & wallet.sanitizeId(serial))>
<cfset wallet.writePassDirectory(eventPass, workDirectory, expandPath("./samples/event-ticket"))>
<cfset appleResult = wallet.generateApplePass(workDirectory)>

<cfif structKeyExists(url, "download") AND url.download EQ "apple" AND isBoolean(appleResult.get("success")) AND appleResult.get("success")>
	<cfset wallet.downloadPkpass(appleResult.get("passPath"))>
	<cfabort>
</cfif>

<cfset issuerId = toString(configValue(config, "issuerId", ""))>
<cfset classBody = "">
<cfset googleObject = "">
<cfset classResult = wallet.interpretGoogleClassResponse(0, "")>
<cfset saveResult = wallet.interpretGoogleClassResponse(0, "")>
<cfset classResult.put("success", false)>
<cfset classResult.put("errorMessage", "Google issuer id is not configured.")>
<cfset saveResult.put("success", false)>
<cfset saveResult.put("errorMessage", "Google issuer id is not configured.")>

<cfif len(issuerId)>
	<cfset classBody = wallet.buildGoogleClass(
		issuerId = issuerId,
		classSuffix = "event-ticket",
		issuerName = toString(configValue(config, "organizationName", "")),
		hexBackgroundColor = toString(configValue(config, "hexBackgroundColor", "")),
		logoUri = toString(configValue(config, "logoUri", ""))
	)>
	<cfset googleObject = wallet.buildGoogleEventObject(
		issuerId = issuerId,
		classSuffix = "event-ticket",
		serialNumber = serial,
		organizationName = toString(configValue(config, "organizationName", "")),
		eventName = eventName,
		venue = venue,
		eventDate = eventDate,
		holder = holder,
		hexBackgroundColor = toString(configValue(config, "hexBackgroundColor", ""))
	)>
	<cfset classResult = wallet.createGoogleClass(classBody)>
	<cfset saveResult = wallet.issueGoogleSaveLink(googleObject, classBody, configValue(config, "origins", []))>
</cfif>

<cfset response = createObject("java", "java.util.LinkedHashMap").init()>
<cfset apple = createObject("java", "java.util.LinkedHashMap").init()>
<cfset google = createObject("java", "java.util.LinkedHashMap").init()>
<cfset apple.put("success", appleResult.get("success"))>
<cfset apple.put("passPath", toString(appleResult.get("passPath")))>
<cfset apple.put("errorMessage", toString(appleResult.get("errorMessage")))>
<cfset classOk = isBoolean(classResult.get("success")) AND classResult.get("success")>
<cfset saveOk = isBoolean(saveResult.get("success")) AND saveResult.get("success")>
<cfset googleError = "">
<cfif NOT classOk AND len(trim(toString(classResult.get("errorMessage"))))>
	<cfset googleError = trim(toString(classResult.get("errorMessage")))>
</cfif>
<cfif NOT saveOk AND len(trim(toString(saveResult.get("errorMessage")))) AND toString(saveResult.get("errorMessage")) NEQ googleError>
	<cfset googleError = trim(listAppend(googleError, trim(toString(saveResult.get("errorMessage"))), " "))>
</cfif>
<cfset google.put("classSuccess", classOk)>
<cfset google.put("classId", toString(classResult.get("classId")))>
<cfset google.put("saveSuccess", saveOk)>
<cfset google.put("saveUrl", toString(saveResult.get("passURL")))>
<cfset google.put("errorMessage", googleError)>
<cfset response.put("apple", apple)>
<cfset response.put("google", google)>

<cfheader name="Cache-Control" value="no-store">
<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#wallet.toJson(response)#</cfoutput>
