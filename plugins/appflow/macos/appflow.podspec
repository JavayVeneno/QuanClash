Pod::Spec.new do |s|
  s.name             = 'appflow'
  s.version          = '0.0.1'
  s.summary          = 'QuanClash AppFlow macOS application discovery and icon plugin.'
  s.description      = <<-DESC
QuanClash AppFlow native macOS plugin for discovering installed/running .app bundles, extracting Squircle icons, and inspecting Mach-O executables.
                       DESC
  s.homepage         = 'https://github.com/JavayVeneno/QuanClash'
  s.license          = { :type => 'GPL-3.0' }
  s.author           = { 'QuanClash' => 'dev@quanclash.app' }
  s.source           = { :path => '.' }
  s.source_files     = 'appflow/Sources/appflow/**/*'
  s.dependency 'FlutterMacOS'

  s.platform = :osx, '11.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
