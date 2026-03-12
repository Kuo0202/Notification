//
//  ContentView.swift
//  StepCounterApp
//
//  Created by TYK on 2025/2/19.
//

import Firebase
import FirebaseDatabase
import HealthKit
import SwiftUI

// MARK: - HealthKitManager

class HealthKitManager {
    let healthStore = HKHealthStore()
    
    /// 請求讀取步數資料的權限
    func requestAuthorization(completion: @escaping (Bool, Error?) -> Void) {
        guard HKHealthStore.isHealthDataAvailable() else {
            completion(false, nil)
            return
        }
        
        guard let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            completion(false, nil)
            return
        }
        
        let typesToShare: Set<HKSampleType> = [] // 若僅讀取資料則留空
        let typesToRead: Set<HKObjectType> = [stepCountType]
        
        healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead) { success, error in
            DispatchQueue.main.async {
                completion(success, error)
            }
        }
    }
    
    /// 查詢從 startDate 到 endDate 的步數
    func querySteps(from startDate: Date, to endDate: Date, completion: @escaping (Int, Error?) -> Void) {
        guard let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            completion(0, nil)
            return
        }
        
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
        
        let query = HKStatisticsQuery(quantityType: stepCountType, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, statistics, error in
            if let error = error {
                DispatchQueue.main.async {
                    completion(0, error)
                }
                return
            }
            
            var steps = 0
            if let sum = statistics?.sumQuantity() {
                steps = Int(sum.doubleValue(for: HKUnit.count()))
            }
            DispatchQueue.main.async {
                completion(steps, nil)
            }
        }
        
        healthStore.execute(query)
    }
}

// MARK: - Main ContentView

struct ContentView: View {
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                NavigationLink(destination: RecordView()) {
                    Text("記錄開始時間")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                NavigationLink(destination: QueryView()) {
                    Text("查詢步數")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                Spacer()
            }
            .padding()
            .navigationTitle("App Clip Demo")
        }
    }
}

// MARK: - RecordView

struct RecordView: View {
    @State private var userID: String = ""
    @State private var message: String = ""
    
    // 取得 Firebase 資料庫參考
    let ref = Database.database().reference()
    
    var body: some View {
        VStack(spacing: 20) {
            Text("首次紀錄")
                .font(.title)
            
            TextField("請輸入您的ID", text: $userID)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .padding(.horizontal)
            
            Button(action: recordStartTime) {
                Text("記錄開始時間")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue.opacity(0.8))
                    .foregroundColor(.white)
                    .cornerRadius(8)
            }
            
            if !message.isEmpty {
                Text(message)
                    .foregroundColor(message.contains("失敗") ? .red : .green)
            }
            
            Spacer()
        }
        .padding()
        .navigationTitle("記錄開始")
    }
    
    // 寫入 Firebase 的函式
    func recordStartTime() {
        guard !userID.isEmpty else {
            message = "請先輸入ID"
            return
        }
        
        let startTime = Date().timeIntervalSince1970 // 以 Unix 時間戳記儲存
        let data: [String: Any] = [
            "startTime": startTime
        ]
        
        // 儲存到 Firebase 路徑 records/{userID}
        ref.child("records").child(userID).setValue(data) { error, _ in
            if let error = error {
                message = "儲存失敗: \(error.localizedDescription)"
            } else {
                message = "開始時間已記錄"
            }
        }
    }
}

// MARK: - QueryView 使用 HealthKitManager

struct QueryView: View {
    @State private var userID: String = ""
    @State private var stepCount: Int?
    @State private var message: String = ""
    @State private var showSettingsAlert = false
    
    let ref = Database.database().reference()
    let healthKitManager = HealthKitManager() // 使用 HealthKitManager 來處理 HealthKit 邏輯
    
    var body: some View {
        VStack(spacing: 20) {
            Text("步數查詢")
                .font(.title)
            
            TextField("請輸入您的ID", text: $userID)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .padding(.horizontal)
            
            Button(action: queryStepCount) {
                Text("查詢步數")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.green.opacity(0.8))
                    .foregroundColor(.white)
                    .cornerRadius(8)
            }
            
            if let stepCount = stepCount {
                Text("從開始到現在的步數：\(stepCount)")
                    .font(.headline)
            }
            
            if !message.isEmpty {
                Text(message)
                    .foregroundColor(.red)
            }
            
            Spacer()
        }
        .padding()
        .navigationTitle("查詢步數")
        .onAppear {
            // 請求 HealthKit 權限
            healthKitManager.requestAuthorization { success, _ in
                if !success {
                    // 如果授權失敗，顯示提示並引導使用者前往設定
                    message = "HealthKit 授權失敗，請至設定中重新開啟權限。"
                    showSettingsAlert = true
                }
            }
        }
        // 當 showSettingsAlert 為 true 時，顯示一個 Alert 提示使用者前往設定
        .alert(isPresented: $showSettingsAlert) {
            Alert(title: Text("權限不足"),
                  message: Text("請至 iOS 設定中，允許本 App 存取健康資料。"),
                  primaryButton: .default(Text("設定"), action: {
                      // 開啟 App 設定頁面
                      if let appSettings = URL(string: UIApplication.openSettingsURLString) {
                          UIApplication.shared.open(appSettings, options: [:], completionHandler: nil)
                      }
                  }),
                  secondaryButton: .cancel(Text("稍後再說")))
        }
    }
    
    func queryStepCount() {
        guard !userID.isEmpty else {
            message = "請先輸入ID"
            return
        }
        
        // 從 Firebase 讀取記錄
        ref.child("records").child(userID).observeSingleEvent(of: .value) { snapshot in
            if let value = snapshot.value as? [String: Any],
               let startTimeInterval = value["startTime"] as? TimeInterval
            {
                let startDate = Date(timeIntervalSince1970: startTimeInterval)
                let endDate = Date()
                // 使用 HealthKitManager 查詢步數
                healthKitManager.querySteps(from: startDate, to: endDate) { steps, error in
                    if let error = error {
                        message = "查詢失敗: \(error.localizedDescription)"
                        stepCount = nil
                    } else {
                        stepCount = steps
                        message = ""
                    }
                }
            } else {
                DispatchQueue.main.async {
                    message = "找不到該 ID 的紀錄"
                    stepCount = nil
                }
            }
        }
    }
}
