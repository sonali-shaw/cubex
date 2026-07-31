#!/bin/sh
# Regenerates CubeApp.xcodeproj from project.yml via xcodegen, then patches
# the project file format down to a version this machine's Xcode (15.4)
# understands — xcodegen 2.46 defaults to objectVersion 77 (Xcode 16+'s
# format), which Xcode 15.4 refuses to open at all ("future Xcode project
# file format"). The project doesn't use any version-77-specific features
# (no file-system-synchronized groups), so just lowering the version number
# is safe.
set -e
cd "$(dirname "$0")"
xcodegen generate
sed -i '' 's/objectVersion = 77;/objectVersion = 56;/; s/preferredProjectObjectVersion = 77;/preferredProjectObjectVersion = 56;/' CubeApp.xcodeproj/project.pbxproj
echo "Regenerated and patched for Xcode 15.4 compatibility."
