// The local gallery (D; architecture.md 6 Output): index.html beside the frames, with the contact sheets, the pairs
// and the checks' summary. Relative links only; no server.

import Foundation

struct Gallery {
    var sheets: [(path: String, title: String)] = []
    var pairs: [(path: String, title: String)] = []
    var summary = ""

    func html() -> String {
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        }
        var h = """
        <!doctype html><html lang="en"><meta charset="utf-8"><title>Stillburn snapshots</title>
        <style>body{background:#0B0C0E;color:#EAE6DD;font:13px/1.5 -apple-system,sans-serif;margin:24px}
        h1,h2{font-weight:400;letter-spacing:.08em}img{max-width:100%;border:1px solid #2a2a2e;margin:8px 0 24px}
        a{color:#C9E7E2}figure{margin:0}figcaption{opacity:.7}</style>
        <h1>Stillburn snapshots</h1><p>
        """
        h += esc(summary) + "</p><p>Checks: <a href=\"layout-diff.json\">layout-diff.json</a> · <a href=\"overflow.json\">overflow.json</a> · "
            + "<a href=\"ocr.json\">ocr.json</a> (<a href=\"ocr-dropped.json\">dropped</a>) · <a href=\"yellow.json\">yellow.json</a> · "
            + "<a href=\"strings.json\">strings.json</a> · "
            + "<a href=\"layout.json\">layout.json</a></p>\n<h2>Contact sheets</h2>\n"
        for s in sheets { h += "<figure><figcaption>\(esc(s.title))</figcaption><img src=\"\(s.path)\" loading=\"lazy\"></figure>\n" }
        h += "<h2>Web | native</h2>\n"
        for p in pairs { h += "<figure><figcaption>\(esc(p.title))</figcaption><img src=\"\(p.path)\" loading=\"lazy\"></figure>\n" }
        return h + "</html>\n"
    }
}
