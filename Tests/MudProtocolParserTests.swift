import XCTest
@testable import WuShenMud

final class MudProtocolParserTests: XCTestCase {
    func testJSON5RolesAndSingleQuotedUnquotedKeys() throws {
        let raw = "{type:'roles',roles:[{name:'无名侠客',title:'<HIY>武神</HIY>',id:'role_demo_001',},]}"
        let parsed = try JSON5Parser.parse(raw)
        XCTAssertEqual(parsed["type"].string, "roles")
        XCTAssertEqual(parsed["roles"][0]["name"].string, "无名侠客")
        XCTAssertEqual(parsed["roles"][0]["id"].string, "role_demo_001")
    }

    func testJSON5PackTupleWithCustomGearFlag() throws {
        let raw = """
        {type:"dialog",dialog:"pack",money:125800,eq_group:1,max_item_count:80,items:[["<ORD>赤霄神剑</ORD>","item_991",1,6,"柄",500000,1,0,0,0,0,1,4,1]]}
        """
        let parsed = try JSON5Parser.parse(raw)
        XCTAssertEqual(parsed["dialog"].string, "pack")
        XCTAssertEqual(parsed["money"].int, 125800)
        let tuple = try XCTUnwrap(parsed["items"][0].array)
        let packItem = try XCTUnwrap(MudPackItem.fromTuple(tuple))
        XCTAssertEqual(packItem.id, "item_991")
        XCTAssertEqual(packItem.plainName, "赤霄神剑")
        XCTAssertEqual(packItem.grade, 6)
        XCTAssertTrue(packItem.canEquip)
        XCTAssertTrue(packItem.isLocked)
        XCTAssertTrue(packItem.isCustom)
    }

    func testRichTextInlineCommandsAndUnclosedTags() {
        let raw = "石台旁有一眼<hig cmd='drink_spring'>冷泉</hig>与一块<cmd cmd=\"lookobei\">古碑</cmd>。<HIK>四周静悄悄的。<HIK>"
        let parsed = MudRichText.parse(raw)
        XCTAssertTrue(parsed.plainText.contains("冷泉"))
        XCTAssertTrue(parsed.plainText.contains("四周静悄悄的。"))
        XCTAssertEqual(parsed.inlineCommands.count, 2)
        XCTAssertEqual(parsed.inlineCommands[0].label, "冷泉")
        XCTAssertEqual(parsed.inlineCommands[0].command, "drink_spring")
        XCTAssertEqual(parsed.inlineCommands[1].command, "lookobei")
    }

    func testLineDividerAndCurrencyFormatter() {
        let line = MudRichText.parse("<line>铸剑庐词条一览</line>")
        XCTAssertEqual(line.dividerTitle, "铸剑庐词条一览")
        XCTAssertEqual(MudCurrencyFormatter.formatCopper(120508), "12金 5银 8铜")
        XCTAssertEqual(MudCurrencyFormatter.formatCopper(0), "0铜")

        var comps = URLComponents()
        comps.scheme = MudRichText.commandURLScheme
        comps.host = "run"
        comps.queryItems = [URLQueryItem(name: "c", value: "buy 1 drug/jinchuang from seller")]
        let url = try XCTUnwrap(comps.url)
        XCTAssertEqual(MudRichText.decodeCommandURL(url), "buy 1 drug/jinchuang from seller")
    }
}
