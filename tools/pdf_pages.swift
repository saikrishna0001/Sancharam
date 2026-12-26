// Renders every page of a PDF to JPEG with macOS PDFKit (no extra installs).
// Used to view the master reference (docs/master_reference/*.pdf) page by page.
// Build: swiftc -O tools/pdf_pages.swift -o <scratch>/pdf_pages
// Run:   <scratch>/pdf_pages "<file.pdf>" <out_dir> [width_px=1400]  -> page_01.jpg ...
import AppKit
import PDFKit

let args = CommandLine.arguments
guard args.count >= 3, let doc = PDFDocument(url: URL(fileURLWithPath: args[1])) else {
    print("usage: pdf_pages <file.pdf> <out_dir> [width_px]")
    exit(1)
}
let outDir = args[2]
let width = CGFloat(Double(args.count > 3 ? args[3] : "1400") ?? 1400)
for i in 0..<doc.pageCount {
    guard let page = doc.page(at: i) else { continue }
    let box = page.bounds(for: .mediaBox)
    let scale = width / box.width
    let img = page.thumbnail(of: NSSize(width: box.width * scale, height: box.height * scale), for: .mediaBox)
    if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
       let jpg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) {
        try? jpg.write(to: URL(fileURLWithPath: String(format: "%@/page_%02d.jpg", outDir, i + 1)))
    }
}
print("pages", doc.pageCount)
