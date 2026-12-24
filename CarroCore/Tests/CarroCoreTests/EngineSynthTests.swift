import XCTest
@testable import CarroCore

final class EngineSynthTests: XCTestCase {
    func testFiringFrequency() {
        XCTAssertEqual(EngineCatalog.engine(id: "v8-classico").firingFrequency(rpm: 3000), 200, accuracy: 0.0001)
        XCTAssertEqual(EngineCatalog.engine(id: "i4-otto").firingFrequency(rpm: 3000), 100, accuracy: 0.0001)
        // Rotativo de 2 rotores: uma explosão por rotor a cada volta do veio.
        XCTAssertEqual(EngineCatalog.engine(id: "rotativo").firingFrequency(rpm: 3000), 100, accuracy: 0.0001)
    }

    func testCatalogHasTwelveEngines() {
        let all = EngineCatalog.all
        XCTAssertEqual(all.count, 12)
        XCTAssertEqual(Set(all.map { $0.id }).count, 12)
        for engine in all {
            XCTAssertLessThan(engine.idleRPM, engine.redlineRPM)
            XCTAssertFalse(engine.harmonics.isEmpty)
            XCTAssertFalse(engine.firingPattern.isEmpty)
        }
    }

    func testEveryEngineIsAudibleFiniteAndBounded() {
        for index in EngineCatalog.all.indices {
            let synth = EngineSynth(sampleRate: 48_000, engineIndex: index)
            var controls = SynthControls()
            controls.engineIndex = index
            controls.rpm = 3000
            controls.throttle = 0.6
            controls.boost = 0.5
            synth.set(controls)
            let out = synth.render(frames: 24_000)
            let all = out.left + out.right
            XCTAssertTrue(all.allSatisfy { $0.isFinite && abs($0) <= 1 })
            XCTAssertGreaterThan(rms(out.left.suffix(12_000)), 0.02, EngineCatalog.all[index].name)
        }
    }

    func testSilentWithEngineOff() {
        let synth = EngineSynth(sampleRate: 44_100)
        let out = synth.render(frames: 4410)
        XCTAssertLessThan(out.left.map { abs($0) }.max() ?? 1, 0.0001)
    }

    func testTurboIsPannedToItsSide() {
        let index = EngineCatalog.index(of: "i5-turbo")  // turbo do lado esquerdo
        let synth = EngineSynth(sampleRate: 48_000, engineIndex: index)
        var controls = SynthControls()
        controls.engineIndex = index
        controls.rpm = 4000
        controls.throttle = 1
        controls.boost = 1
        controls.engineVolume = 0
        controls.turboVolume = 1
        synth.set(controls)
        let out = synth.render(frames: 24_000)
        XCTAssertGreaterThan(rms(out.left.suffix(12_000)), 2 * rms(out.right.suffix(12_000)))
    }

    func testNoPopsWithZeroFactor() {
        // Acelerador a fundo a 5000 rpm durante 1 s e largar: o 5 cilindros dá estalos, salvo com o fator 0.
        func pops(level: Double) -> Int {
            let index = EngineCatalog.index(of: "i5-turbo")
            let synth = EngineSynth(sampleRate: 48_000, engineIndex: index)
            var controls = SynthControls()
            controls.engineIndex = index
            controls.rpm = 5000
            controls.throttle = 1
            controls.popsLevel = level
            synth.set(controls)
            _ = synth.render(frames: 48_000)
            controls.throttle = 0
            synth.set(controls)
            _ = synth.render(frames: 48_000)
            return synth.popCount
        }
        XCTAssertGreaterThan(pops(level: 1), 0)
        XCTAssertEqual(pops(level: 0), 0)
    }

    func testSimulatedBoost() {
        XCTAssertEqual(EngineSynth.simulatedBoost(rpm: 1000, throttle: 1), 0)
        XCTAssertEqual(EngineSynth.simulatedBoost(rpm: 4000, throttle: 1), 1)
        XCTAssertEqual(EngineSynth.simulatedBoost(rpm: 2500, throttle: 0.8), 0.4, accuracy: 0.0001)
    }

    func testLiftDetector() {
        var quick = LiftDetector()
        var lifts = 0
        for _ in 0..<50 { if quick.update(throttle: 0.8, dt: 0.01) { lifts += 1 } }
        for _ in 0..<50 { if quick.update(throttle: 0, dt: 0.01) { lifts += 1 } }
        XCTAssertEqual(lifts, 1)

        // Levantar o pé devagar (4 s) não conta.
        var slow = LiftDetector()
        lifts = 0
        for _ in 0..<50 { _ = slow.update(throttle: 0.8, dt: 0.01) }
        for k in 0...400 { if slow.update(throttle: 0.8 * (1 - Double(k) / 400), dt: 0.01) { lifts += 1 } }
        XCTAssertEqual(lifts, 0)

        // À cadência do OBD (10 por segundo) também deteta.
        var obd = LiftDetector()
        for _ in 0..<10 { _ = obd.update(throttle: 0.9, dt: 0.1) }
        XCTAssertTrue(obd.update(throttle: 0.05, dt: 0.1))
    }

    private func rms<C: Collection>(_ samples: C) -> Float where C.Element == Float {
        guard !samples.isEmpty else { return 0 }
        let sum = samples.reduce(Float(0)) { $0 + $1 * $1 }
        return (sum / Float(samples.count)).squareRoot()
    }
}
