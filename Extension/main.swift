//
//  main.swift
//  Extension
//
//  Created by noppe on 2023/01/12.
//

import CoreMediaIO
import Foundation

let providerSource = ExtensionProviderSource(clientQueue: nil)
CMIOExtensionProvider.startService(provider: providerSource.provider)

CFRunLoopRun()
