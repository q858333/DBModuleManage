Pod::Spec.new do |s|
  s.name = 'DBModuleManage'
  s.version = '0.1.0'
  s.summary = 'Objective-C module lifecycle and message bus.'
  s.homepage = 'https://github.com/q858333/DBModuleManage'
  s.author = 'dengsir'
  s.license = { :type => 'All rights reserved', :text => 'See the copyright notices in the source files.' }
  s.source = { :git => 'https://github.com/q858333/DBModuleManage.git', :tag => s.version.to_s }

  s.ios.deployment_target = '13.0'
  s.osx.deployment_target = '10.15'
  s.requires_arc = true
  s.frameworks = 'Foundation'

  root = 'DBModuleManage/DBModuleManage'
  s.source_files = "#{root}/DBModule.{h,m}",
                   "#{root}/MessageBus/*.{h,m}",
                   "#{root}/Module/ModuleManager/*.{h,m}"
  # 公共头文件使用相对路径导入，集成时需要保留目录层级。
  s.header_mappings_dir = root
  s.private_header_files = "#{root}/MessageBus/DBObserver.h"
end
