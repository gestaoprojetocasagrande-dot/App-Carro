import XCTest
@testable import CarroCore

final class DrivingTests: XCTestCase {
    /// Caixa de 5 velocidades, em km/h por 1000 rpm.
    let ratios = [7.5, 13.5, 20.0, 27.0, 34.0]

    /// Sobe cada mudança de 1500 a 3500 rpm (velocidade em km/h inteiros, como o OBD) e troca de mudança
    /// com a embraiagem: as rotações caem com a velocidade parada.
    func driveThroughGears(_ estimator: inout GearEstimator) {
        for (index, ratio) in ratios.enumerated() {
            for k in 0..<50 {
                let rpm = ((1500 + 2000 * Double(k) / 49) * 4).rounded() / 4
                _ = estimator.update(rpm: rpm, speed: (rpm * ratio / 1000).rounded())
            }
            guard index + 1 < ratios.count else { continue }
            let speed = (3500 * ratio / 1000).rounded()
            let nextRPM = speed * 1000 / ratios[index + 1]
            for k in 1...5 {
                _ = estimator.update(rpm: 3500 + (nextRPM - 3500) * Double(k) / 6, speed: speed)
            }
        }
    }

    func testLearnsGearRatios() {
        var estimator = GearEstimator()
        driveThroughGears(&estimator)
        let learned = estimator.learnedRatios
        XCTAssertEqual(learned.count, 5)
        for (got, want) in zip(learned, ratios) {
            XCTAssertEqual(got, want, accuracy: want * 0.03)
        }
    }

    func testEstimatesGearAfterLearning() {
        var estimator = GearEstimator()
        driveThroughGears(&estimator)
        var gear: Int?
        for _ in 0..<6 { gear = estimator.update(rpm: 2000, speed: 40) }
        XCTAssertEqual(gear, 3)
        for _ in 0..<6 { gear = estimator.update(rpm: 2500, speed: 85) }
        XCTAssertEqual(gear, 5)
    }

    func testStoppedOrSlippingShowsNoGear() {
        var estimator = GearEstimator()
        driveThroughGears(&estimator)
        XCTAssertNil(estimator.update(rpm: 850, speed: 0))
        // Embraiagem a patinar: a razão salta de leitura para leitura.
        var gear: Int?
        for k in 0..<10 { gear = estimator.update(rpm: 2500, speed: k % 2 == 0 ? 22 : 38) }
        XCTAssertNil(gear)
    }

    func testSavedClustersAreReused() {
        var learner = GearEstimator()
        driveThroughGears(&learner)
        var restored = GearEstimator(clusters: learner.clusters)
        var gear: Int?
        for _ in 0..<6 { gear = restored.update(rpm: 3000, speed: 22) }
        XCTAssertEqual(gear, 1)
    }

    func testThrottleCalibration() {
        var calibration = ThrottleCalibration()
        XCTAssertEqual(calibration.normalize(0.15), 0, accuracy: 0.001)
        XCTAssertEqual(calibration.normalize(0.45), 0.5, accuracy: 0.001)
        XCTAssertEqual(calibration.normalize(0.95), 1, accuracy: 0.001)
        XCTAssertEqual(calibration.normalize(0.55), 0.5, accuracy: 0.001)
    }
}
