import SwiftUI
import AuthenticationServices

struct LoginView: View {
    @AppStorage("isLoggedIn") private var isLoggedIn = false

    var body: some View {
        ZStack {
            Paper.bg2.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                Text("Plann.")
                    .font(.system(size: 54, weight: .bold, design: .serif))
                    .foregroundStyle(Paper.ink)
                Text("연 · 월 · 주 · 일을 하나로 잇는\n나만의 계획 노트")
                    .multilineTextAlignment(.center)
                    .font(.subheadline)
                    .foregroundStyle(Paper.ink2)
                    .padding(.top, 12)
                Spacer()

                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName]
                } onCompletion: { result in
                    switch result {
                    case .success:
                        isLoggedIn = true
                    case .failure:
                        break
                    }
                }
                .signInWithAppleButtonStyle(.black)
                .frame(height: 50)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                Button("로컬로 시작하기") {
                    isLoggedIn = true
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Paper.ink2)
                .padding(.top, 14)

                Text("데이터는 본인 기기와 iCloud에만 저장돼요.")
                    .font(.caption2)
                    .foregroundStyle(Paper.ink3)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
            }
            .padding(.horizontal, 30)
            .padding(.bottom, 24)
        }
    }
}
