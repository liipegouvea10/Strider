#!/usr/bin/env bash
set -euo pipefail

if ! ruby -e "require 'xcodeproj'" 2>/dev/null; then
  gem install xcodeproj --version 1.27.0 --user-install --no-document
fi
ruby ios/StriderWatch/install_target.rb
