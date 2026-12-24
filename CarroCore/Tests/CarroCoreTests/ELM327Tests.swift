import XCTest
@testable import CarroCore

final class ELM327Tests: XCTestCase {
    func testRPM() {
        let reply = ELM327.parse("410C1AF8\r\r>")
        XCTAssertEqual(OBDDecode.rpm(ELM327.payload(reply, pid: PID.rpm) ?? []), 1726)
    }

    func testRPMWithSpaces() {
        let reply = ELM327.parse("41 0C 1A F8 \r\r>")
        XCTAssertEqual(OBDDecode.rpm(ELM327.payload(reply, pid: PID.rpm) ?? []), 1726)
    }

    func testSpeed() {
        let reply = ELM327.parse("41 0D 3C\r>")
        XCTAssertEqual(OBDDecode.speed(ELM327.payload(reply, pid: PID.speed) ?? []), 60)
    }

    func testThrottle() {
        let reply = ELM327.parse("41 11 80")
        let value = OBDDecode.throttle(ELM327.payload(reply, pid: PID.throttle) ?? [])
        XCTAssertEqual(value ?? 0, 0.5, accuracy: 0.01)
    }

    func testSupportedBitmap() {
        let reply = ELM327.parse("41 00 BE 3E B8 11\r\r>")
        let set = OBDDecode.supportedPIDs(ELM327.payload(reply, pid: PID.supported00) ?? [], base: 0)
        for pid: UInt8 in [0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x11, 0x13, 0x14, 0x15, 0x1C, 0x20] {
            XCTAssertTrue(set.contains(pid), "PID \(pid) devia ser suportado")
        }
        for pid: UInt8 in [0x02, 0x08, 0x09, 0x0A, 0x10, 0x12, 0x16, 0x1F] {
            XCTAssertFalse(set.contains(pid), "PID \(pid) não devia ser suportado")
        }
        XCTAssertEqual(set.count, 17)
    }

    func testSupportedBitmapFromTwoECUs() {
        let reply = ELM327.parse("4100BE3EB811\r410080000001\r\r>")
        let lines = ELM327.payloads(reply, pid: PID.supported00)
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(OBDDecode.supportedPIDs(lines[1], base: 0), [0x01, 0x20])
        XCTAssertEqual(OBDDecode.supportedPIDs([0x00, 0x00, 0x20, 0x00], base: 0x20), [0x33])
    }

    func testSearchingThenData() {
        let reply = ELM327.parse("SEARCHING...\r410C1AF8\r\r>")
        XCTAssertEqual(OBDDecode.rpm(ELM327.payload(reply, pid: PID.rpm) ?? []), 1726)
    }

    func testSearchingThenUnableToConnect() {
        XCTAssertEqual(ELM327.parse("SEARCHING...\rUNABLE TO CONNECT\r\r>"), .error("UNABLE TO CONNECT"))
    }

    func testNoDataAndUnknown() {
        XCTAssertEqual(ELM327.parse("NO DATA\r\r>"), .noData)
        XCTAssertEqual(ELM327.parse("SEARCHING...\rNO DATA\r\r>"), .noData)
        XCTAssertEqual(ELM327.parse("?\r\r>"), .unknownCommand)
        XCTAssertEqual(ELM327.parse("\r\r>"), .noData)
        XCTAssertNil(ELM327.payload(.noData, pid: PID.rpm))
    }

    func testEchoIsIgnored() {
        let reply = ELM327.parse("010D\r410D3C\r\r>")
        XCTAssertEqual(OBDDecode.speed(ELM327.payload(reply, pid: PID.speed) ?? []), 60)
    }

    func testCommandAndBoost() {
        XCTAssertEqual(PID.command(PID.rpm), "010C")
        XCTAssertEqual(PID.command(PID.baro), "0133")
        XCTAssertEqual(OBDDecode.boostBar(mapKPa: 181, baroKPa: 101), 0.8, accuracy: 0.0001)
    }
}
