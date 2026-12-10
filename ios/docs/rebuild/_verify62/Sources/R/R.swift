public enum Door: String, Sendable, CaseIterable { case work, love }
public func trimJS(_ s: String) -> String { String(String.UnicodeScalarView(s.unicodeScalars.drop(while: { $0 == " " }))) }
