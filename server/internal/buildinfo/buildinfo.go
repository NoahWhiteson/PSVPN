package buildinfo

// Set at link time: -ldflags="-X .../buildinfo.Commit=..."
var Commit = "unknown"