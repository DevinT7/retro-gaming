import AppKit

let args = CommandLine.arguments
if args.count > 1 && args[1] == "--selftest" {
    SelfTest.run(args: args)
}
if args.count > 1 && args[1] == "--make-icon" {
    MainActor.assumeIsolated { IconRenderer.run(args: args) }
}
RetroShelfApp.main()
