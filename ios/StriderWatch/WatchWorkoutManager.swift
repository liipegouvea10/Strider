import Foundation
import HealthKit
import CoreLocation
import Combine

final class WatchWorkoutManager: NSObject, ObservableObject, CLLocationManagerDelegate, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
  static let shared = WatchWorkoutManager()
  @Published private(set) var run: WatchWorkout?
  @Published private(set) var summary: WatchWorkout?
  @Published private(set) var paused = false
  @Published private(set) var gpsReady = false
  @Published private(set) var heart: Double?
  @Published var message: String?
  @Published private(set) var seconds: Double = 0
  private let store = HKHealthStore()
  private let gps = CLLocationManager()
  private var session: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  private var openStart: Double?
  private var openUptime: Double = 0
  private var timer: Timer?
  private var finishing = false
  private var authorizing = false
  private var lastHeartDate = Date.distantPast
  private var latest: CLLocation?
  private let transfer = WatchTransfer.shared
  private struct Checkpoint: Codable { var workout: WatchWorkout; var openStart: Double?; var checkpointMS: Double }
  private var nowMS: Double { Date().timeIntervalSince1970 * 1000 }
  override init() {
    super.init(); gps.delegate = self; gps.desiredAccuracy = kCLLocationAccuracyBest; gps.distanceFilter = 5; gps.activityType = .fitness
    gps.pausesLocationUpdatesAutomatically = false
    if let data = try? Data(contentsOf: transfer.checkpoint), let value = try? JSONDecoder().decode(Checkpoint.self, from: data) {
      if transfer.isQueued(value.workout.run_id) {
        try? FileManager.default.removeItem(at: transfer.checkpoint)
      } else {
      var saved = value.workout
      if let start = value.openStart, value.checkpointMS > start { saved.intervals.append([start, value.checkpointMS]) }
      saved.active_ms = saved.intervals.reduce(0) { $0 + $1[1] - $1[0] }
      run = saved; paused = true; seconds = saved.active_ms / 1000
      message = "Treino recuperado e pausado."
      }
    }
    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      guard let self = self else { return }
      self.seconds = self.activeMS / 1000
      self.gpsReady = self.latest.map { $0.horizontalAccuracy > 0 && $0.horizontalAccuracy <= 20 && abs($0.timestamp.timeIntervalSinceNow) < 15 } ?? false
      if self.run != nil { self.checkpoint() }
      if Int(Date().timeIntervalSince1970) % 60 == 0 { self.transfer.flush() }
    }
  }
  private var activeMS: Double {
    (run?.intervals.reduce(0) { $0 + $1[1] - $1[0] } ?? 0) + (openStart == nil ? 0 : max(0, ProcessInfo.processInfo.systemUptime - openUptime) * 1000)
  }
  func prepare() {
    transfer.refreshAccount(); transfer.flush()
    if gps.authorizationStatus == .notDetermined { gps.requestWhenInUseAuthorization() }
    else if gps.authorizationStatus == .authorizedWhenInUse || gps.authorizationStatus == .authorizedAlways { gps.startUpdatingLocation() }
    else { message = "Autorize a localização nas configurações do relógio." }
  }
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways { manager.startUpdatingLocation() }
  }
  func start() {
    guard run == nil, !finishing, !authorizing else { return }
    guard UUID(uuidString: transfer.owner) != nil else { message = "Abra o Strider no iPhone para vincular sua conta."; return }
    guard gpsReady else { message = "Aguarde um sinal GPS preciso."; prepare(); return }
    guard transfer.pending < 100 else { message = "Sincronize os treinos pendentes com o iPhone."; return }
    guard HKHealthStore.isHealthDataAvailable() else { message = "Saúde indisponível neste relógio."; return }
    let read: Set<HKObjectType> = [HKObjectType.quantityType(forIdentifier: .heartRate)!, HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!]
    authorizing = true
    store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: read) { [weak self] success, _ in
      DispatchQueue.main.async {
        guard let self = self else { return }; self.authorizing = false
        guard success, self.store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { self.message = "Autorize o registro de treinos no app Saúde."; return }
        guard self.run == nil else { return }
        do {
          let config = HKWorkoutConfiguration(); config.activityType = .running; config.locationType = .outdoor
          let s = try HKWorkoutSession(healthStore: self.store, configuration: config)
          self.attach(s)
          let date = Date(); self.run = WatchWorkout(owner: self.transfer.owner, device_id: self.transfer.device, started_ms: date.timeIntervalSince1970 * 1000)
          self.summary = nil; self.message = nil; self.heart = nil; self.lastHeartDate = .distantPast; self.paused = false
          self.openStart = date.timeIntervalSince1970 * 1000; self.openUptime = ProcessInfo.processInfo.systemUptime
          s.startActivity(with: date)
          self.builder?.beginCollection(withStart: date) { success, _ in if !success { DispatchQueue.main.async { self.message = "Sensores indisponíveis; GPS preservado." } } }
          self.gps.startUpdatingLocation(); self.checkpoint(); WatchVoiceCoach.shared.say("Corrida iniciada.", priority: true)
        } catch { self.message = "Não foi possível iniciar o treino. Tente novamente." }
      }
    }
  }
  private func attach(_ s: HKWorkoutSession) {
    session = s; s.delegate = self
    let b = s.associatedWorkoutBuilder(); builder = b; b.delegate = self
    b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: s.workoutConfiguration)
  }
  func recover() {
    store.recoverActiveWorkoutSession { [weak self] recovered, _ in
      DispatchQueue.main.async {
        guard let self = self, let recovered = recovered else { return }
        guard self.run != nil else { recovered.end(); return }
        self.attach(recovered); recovered.pause(); self.paused = true; self.gps.startUpdatingLocation()
      }
    }
  }
  func pause() {
    guard run != nil, !paused else { return }
    WatchVoiceCoach.shared.say("Corrida pausada.", priority: true)
    if let start = openStart { run?.intervals.append([start, start + max(0, ProcessInfo.processInfo.systemUptime - openUptime) * 1000]) }
    openStart = nil; paused = true; seconds = activeMS / 1000; session?.pause(); checkpoint()
  }
  func resume() {
    guard run != nil, paused, !finishing else { return }
    // Recovered workouts require HealthKit recovery before resuming background execution.
    guard session != nil else { message = "Recupere o treino ou salve o percurso já registrado."; recover(); return }
    message = nil
    openStart = nowMS; openUptime = ProcessInfo.processInfo.systemUptime; paused = false; session?.resume(); checkpoint(); WatchVoiceCoach.shared.say("Corrida retomada.", priority: true)
  }
  func save() {
    guard !finishing, run != nil else { return }; pause()
    guard var saved = run, saved.distance_m > 5 else { message = "Registre um percurso antes de salvar ou descarte o treino."; return }
    saved.ended_ms = nowMS; saved.active_ms = activeMS; saved.offset_minutes = TimeZone.current.secondsFromGMT() / 60
    saved.splits = Self.splits(saved)
    do {
      // Commit the signed outbox file before deleting the active checkpoint.
      try transfer.enqueue(saved)
      WatchVoiceCoach.shared.say(WatchCoachWords.finish(km: saved.distance_m / 1000, seconds: Int(saved.active_ms / 1000)), priority: true)
      finishing = true; summary = saved; run = nil; openStart = nil
      try? FileManager.default.removeItem(at: transfer.checkpoint)
      if let s = session { s.stopActivity(with: Date()) } else { finishing = false }
    } catch { checkpoint(); message = "Não foi possível salvar. Seu treino permanece neste relógio." }
  }
  func discard() {
    guard !finishing else { return }
    WatchVoiceCoach.shared.stop()
    builder?.discardWorkout(); session?.end(); session = nil; builder = nil; run = nil; openStart = nil; summary = nil; heart = nil; seconds = 0
    try? FileManager.default.removeItem(at: transfer.checkpoint); transfer.refreshAccount()
  }
  func next() { guard !finishing else { return }; summary = nil; seconds = 0; message = nil; prepare() }
  private func checkpoint() {
    guard var r = run else { return }; r.active_ms = activeMS
    let checkpointMS = openStart.map { $0 + max(0, ProcessInfo.processInfo.systemUptime - openUptime) * 1000 } ?? nowMS
    do { try JSONEncoder().encode(Checkpoint(workout: r, openStart: openStart, checkpointMS: checkpointMS)).write(to: transfer.checkpoint, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    catch { message = "Armazenamento indisponível. Libere espaço antes de continuar." }
  }
  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    for p in locations {
      latest = p; gpsReady = p.horizontalAccuracy > 0 && p.horizontalAccuracy <= 20 && abs(p.timestamp.timeIntervalSinceNow) < 15
      guard run != nil, !paused, gpsReady, let start = openStart, p.timestamp.timeIntervalSince1970 * 1000 >= start, run!.route.count < 20000 else { continue }
      let point = WatchPoint(lat: p.coordinate.latitude, lng: p.coordinate.longitude, t: p.timestamp.timeIntervalSince1970 * 1000, acc: p.horizontalAccuracy, segment: run!.intervals.count, alt: p.verticalAccuracy >= 0 && p.verticalAccuracy <= 20 ? p.altitude : nil, mocked: p.sourceInformation?.isSimulatedBySoftware ?? false)
      if let last = run!.route.last {
        guard point.t > last.t else { continue }
        if last.segment == point.segment {
          let d = Self.meters(last, point), dt = (point.t - last.t) / 1000
          guard d >= max(3, min(8, max(last.acc, point.acc) * 0.5)), d / dt * 3.6 <= 45 else { continue }
          run?.distance_m += d
        }
      }
      run?.route.append(point)
      let km = run!.distance_m / 1000, n = Int(km), last = run!.voice_km ?? 0
      if n > last {
        run?.voice_km = n
        checkpoint()
        for k in (last + 1)...n { WatchVoiceCoach.shared.say(WatchCoachWords.kilometer(k, km: km, seconds: Int(activeMS / 1000))) }
      }
      checkpoint()
    }
  }
  static func splits(_ r: WatchWorkout) -> [WatchSplit] {
    var result: [WatchSplit] = []; var partialM = 0.0, partialMS = 0.0, elevation = 0.0, lastMS = 0.0
    var hasElevation = true
    for (a, b) in zip(r.route, r.route.dropFirst()) where a.segment == b.segment && b.segment < r.intervals.count {
      let m = meters(a, b); guard m > 0 else { continue }
      let before = r.intervals.prefix(b.segment).reduce(0) { $0 + $1[1] - $1[0] }
      let elapsed = before + b.t - r.intervals[b.segment][0], delta = max(0, elapsed - lastMS)
      var rest = m
      while rest > 0.0000001 {
        let part = min(rest, 1000 - partialM); partialM += part; partialMS += delta * part / m
        if let x = a.alt, let y = b.alt { elevation += (y - x) * part / m } else { hasElevation = false }
        if partialM >= 999.999999 {
          result.append(WatchSplit(m: partialM, s: partialMS / 1000, e: hasElevation ? elevation : nil))
          partialM = 0; partialMS = 0; elevation = 0; hasElevation = true
        }
        rest -= part
      }
      lastMS = elapsed
    }
    let extra = max(0, r.active_ms - lastMS)
    if partialM > 0.000001 { result.append(WatchSplit(m: partialM, s: (partialMS + extra) / 1000, e: hasElevation ? elevation : nil)) }
    else if let last = result.popLast() { result.append(WatchSplit(m: last.m, s: last.s + extra / 1000, e: last.e)) }
    return result
  }
  static func meters(_ a: WatchPoint, _ b: WatchPoint) -> Double {
    let r = Double.pi / 180, x = (b.lat - a.lat) * r, y = (b.lng - a.lng) * r
    let v = pow(sin(x / 2), 2) + cos(a.lat * r) * cos(b.lat * r) * pow(sin(y / 2), 2)
    return 6371000 * 2 * atan2(sqrt(v), sqrt(max(0, 1 - v)))
  }
  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { message = "GPS temporariamente indisponível." }
  func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
    DispatchQueue.main.async {
      if toState == .paused, self.run != nil, !self.paused { self.pause() }
      if toState == .stopped {
        guard let b = self.builder else { workoutSession.end(); self.finishing = false; return }
        b.endCollection(withEnd: date) { success, _ in
          if success {
            b.finishWorkout { _, _ in workoutSession.end(); DispatchQueue.main.async { self.finishing = false; self.session = nil; self.builder = nil } }
          } else { workoutSession.end(); DispatchQueue.main.async { self.finishing = false; self.session = nil; self.builder = nil } }
        }
      }
    }
  }
  func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) { DispatchQueue.main.async { self.pause(); self.message = "Treino pausado pelo sistema; percurso preservado." } }
  func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
  func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
    DispatchQueue.main.async {
      guard self.run != nil, !self.paused else { return }
      if let type = HKObjectType.quantityType(forIdentifier: .heartRate), collectedTypes.contains(type), let stats = workoutBuilder.statistics(for: type), let q = stats.mostRecentQuantity(), let interval = stats.mostRecentQuantityDateInterval(), interval.end > self.lastHeartDate {
        let bpm = q.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        if bpm >= 25, bpm <= 250, self.run!.hr.count < 20000 { self.heart = bpm; self.run?.hr.append(HeartPoint(t: self.nowMS, bpm: bpm)); self.lastHeartDate = interval.end }
      }
      if let type = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned), collectedTypes.contains(type), let energy = workoutBuilder.statistics(for: type)?.sumQuantity() { self.run?.kcal = energy.doubleValue(for: .kilocalorie()) }
    }
  }
}
