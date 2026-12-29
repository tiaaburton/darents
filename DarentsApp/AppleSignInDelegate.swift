//
//  AppleSignInDelegate.swift
//  DarentsApp
//
//  Created by Tia Burton on 1/10/26.
//

import Foundation
import AuthenticationServices
import FirebaseAuth
import CryptoKit

class AppleSignInDelegate: NSObject, ASAuthorizationControllerDelegate {
    var onSignInComplete: ((Result<AuthCredential, Error>) -> Void)?
    var currentNonce: String?
    
    func setNonce(_ nonce: String) {
        self.currentNonce = nonce
    }
    
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        if let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential {
            guard let nonce = currentNonce else {
                onSignInComplete?(.failure(AppleSignInError.invalidState))
                return
            }
            
            guard let appleIDToken = appleIDCredential.identityToken else {
                onSignInComplete?(.failure(AppleSignInError.missingToken))
                return
            }
            
            guard let idTokenString = String(data: appleIDToken, encoding: .utf8) else {
                onSignInComplete?(.failure(AppleSignInError.invalidToken))
                return
            }
            
            let credential = OAuthProvider.credential(withProviderID: "apple.com",
                                                      idToken: idTokenString,
                                                      rawNonce: nonce)
            
            onSignInComplete?(.success(credential))
        }
    }
    
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        onSignInComplete?(.failure(error))
    }
    
    enum AppleSignInError: Error, LocalizedError {
        case invalidState
        case missingToken
        case invalidToken
        
        var errorDescription: String? {
            switch self {
            case .invalidState:
                return "Invalid authentication state"
            case .missingToken:
                return "Missing Apple ID token"
            case .invalidToken:
                return "Invalid Apple ID token"
            }
        }
    }
}
