import Foundation

struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ s:String) { errorDescription = s }
}

enum Telegram {
    static let session = URLSession(configuration:.ephemeral)
    static func request(_ token:String,_ method:String,_ fields:[String:String] = [:],_ photo:Data? = nil) throws -> URLRequest {
        guard token.range(of:#"^[0-9]+:[A-Za-z0-9_-]+$"#,options:.regularExpression) != nil,
              let url = URL(string:"https://api.telegram.org/bot" + token + "/" + method)
        else { throw Failure("Check the token from BotFather.") }
        var r = URLRequest(url:url,timeoutInterval:40)
        r.setValue("application/json",forHTTPHeaderField:"Accept")
        if method == "getMe" { return r }
        r.httpMethod = "POST"
        if photo == nil {
            r.setValue("application/json",forHTTPHeaderField:"Content-Type")
            var json:[String:Any] = fields
            if let user = fields["user_id"], let id = Int64(user) { json["user_id"] = id }
            if let chat = fields["chat_id"], let id = Int64(chat) { json["chat_id"] = id }
            r.httpBody = try JSONSerialization.data(withJSONObject:json)
            return r
        }
        let boundary = UUID().uuidString
        r.setValue("multipart/form-data; boundary=" + boundary,forHTTPHeaderField:"Content-Type")
        var body = Data()
        func line(_ s:String) { body.append(Data((s+"\r\n").utf8)) }
        for (name,value) in fields {
            line("--"+boundary)
            line("Content-Disposition: form-data; name=\""+name+"\"")
            line("")
            line(value)
        }
        if let photo {
            line("--"+boundary)
            line("Content-Disposition: form-data; name=\"photo\"; filename=\"image.jpg\"")
            line("Content-Type: image/jpeg")
            line("")
            body.append(photo)
            line("")
        }
        line("--"+boundary+"--")
        r.httpBody = body
        return r
    }
    struct Details {
        let fields:[String:Any]
        var id:Int64? {
            if let n = fields["id"] as? NSNumber { return Int64(n.stringValue) }
            return (fields["id"] as? String).flatMap(Int64.init)
        }
    }
    static func decode(_ data:Data,_ status:Int,_ method:String) throws -> Details {
        let stage = ["getMe":"Bot token","getChat":"Channel","getChatMember":"Posting permissions"][method] ?? "Post"
        let retry = stage == "Post" ? " Check the channel before retrying." : ""
        if status == 401 || status == 404 {
            throw Failure("Telegram didn’t recognize the bot. Copy the full token from BotFather.")
        }
        guard let json = (try? JSONSerialization.jsonObject(with:data)) as? [String:Any] else {
            throw Failure("\(stage) check received an unreadable response (HTTP \(status)). Check your network or proxy.\(retry)")
        }
        guard status == 200, json["ok"] as? Bool == true else {
            if method == "getChat" && status == 400 {
                throw Failure("Channel not found. Check the @username or −100 ID and add the bot as an administrator.")
            }
            let reason = json["description"] as? String ?? "HTTP \(status)"
            throw Failure("\(stage) — \(reason)")
        }
        guard let fields = json["result"] as? [String:Any] else {
            throw Failure("\(stage) returned an unexpected result.\(retry)")
        }
        return Details(fields:fields)
    }
    @discardableResult
    static func call(_ token:String,_ method:String,_ fields:[String:String] = [:],_ photo:Data? = nil, using client:URLSession = session) async throws -> Details {
        let r = try request(token,method,fields,photo)
        let data:Data
        let response:URLResponse
        do { (data,response) = try await client.data(for:r) }
        catch {
            if method.hasPrefix("send") { throw Failure("No confirmation. Check Telegram before retrying.") }
            throw Failure("Couldn’t reach Telegram during \(method). Check your network or proxy.")
        }
        return try decode(data,(response as? HTTPURLResponse)?.statusCode ?? 0,method)
    }
    static func verify(_ token:String,_ channel:String,using client:URLSession = session) async throws -> [String] {
        let me = try await call(token,"getMe",using:client)
        guard let bot = me.id else { throw Failure("Bot check returned no bot ID.") }
        let chat = try await call(token,"getChat",["chat_id":channel],using:client)
        guard chat.fields["type"] as? String == "channel", let id = chat.id, let title = chat.fields["title"] as? String
        else { throw Failure("Choose a broadcast channel.") }
        let member = try await call(token,"getChatMember",["chat_id":String(id),"user_id":String(bot)],using:client)
        guard member.fields["can_post_messages"] as? Bool == true else { throw Failure("Enable Post Messages for this bot in channel administrators.") }
        return [token,String(id),title]
    }
}
