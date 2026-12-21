import Foundation

final class Stub: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let url = request.url!
        let result:String
        switch url.lastPathComponent {
        case "getMe":
            precondition(request.httpMethod == "GET" && request.httpBody == nil)
            result = #"{"id":8765432101,"is_bot":true}"#
        case "getChat":
            precondition(request.value(forHTTPHeaderField:"Content-Type") == "application/json")
            result = #"{"id":-1001234567890,"type":"channel","title":"Daily","photo":{}}"#
        case "getChatMember":
            result = #"{"status":"administrator","can_post_messages":true}"#
        default: fatalError("Unexpected request")
        }
        let response = HTTPURLResponse(url:url,statusCode:200,httpVersion:nil,headerFields:nil)!
        client?.urlProtocol(self,didReceive:response,cacheStoragePolicy:.notAllowed)
        client?.urlProtocol(self,didLoad:Data(("{\"ok\":true,\"result\":" + result + "}").utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
@main enum Tests {
    static func main() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Stub.self]
        let fields = try await Telegram.verify("123:fake","@test",using:URLSession(configuration:config))
        precondition(fields == ["123:fake","-1001234567890","Daily"])
        for (status,body,expected) in [(502,"<html>","502"),(401,"","BotFather"),(400,"{\"ok\":false}","Channel not found"),(200,"{\"ok\":true,\"result\":false}","unexpected")] {
            do {
                _ = try Telegram.decode(Data(body.utf8),status,"getChat")
                fatalError("Expected failure")
            } catch { precondition(error.localizedDescription.contains(expected)) }
        }
        let r = try Telegram.request("123:fake","getChatMember",["chat_id":fields[1],"user_id":"8765432101"])
        let json = try JSONSerialization.jsonObject(with:r.httpBody!) as! [String:Int64]
        precondition(json["user_id"] == 8765432101 && json["chat_id"] == -1001234567890)
        let photo = try Telegram.request("123:fake","sendPhoto",["caption":"hi"],Data([1,2,3]))
        precondition(photo.value(forHTTPHeaderField:"Content-Type")!.hasPrefix("multipart/"))
        print("Connection tests passed")
    }
}
