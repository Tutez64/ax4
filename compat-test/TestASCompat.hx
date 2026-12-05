import utest.Assert.*;

class TestASCompat extends utest.Test {
	function methodWithTwoArgs(a:Int, b:Int):Void {}

	function testFunctionLength() {
		#if (js || cpp)
		var none:ASFunction = function() {};
		var two:ASFunction = function(a:Int, b:Int) {};
		var optional:ASFunction = function(?e:Dynamic) {};
		var method:ASFunction = methodWithTwoArgs;
		equals(0, none.length);
		equals(2, two.length);
		equals(1, optional.length);
		#if cpp
		equals(2, method.length); // a js method closure ($bind) reports 0
		#end
		#else
		pass();
		#end
	}

	function testConstructorOf() {
		var instance:Dynamic = new TestASCompat();
		equals(TestASCompat, ASCompat.constructorOf(instance));
	}

	function testDynSliceString() {
		var reg:Dynamic = "vc4.xyzw";
		equals("4.xyzw", ASCompat.dynSlice(reg, 2));
		equals("xyz", ASCompat.dynSlice(reg, -4, -1));
		equals("", ASCompat.dynSlice(reg, 5, 2));
	}

	public static var embeddedClass:Dynamic = TestASCompat;

	function testDescribeTypeClassStatic() {
		#if flash
		pass(); // flash.Lib.describeType gives the declared type
		#else
		var typeXml = ASCompat.describeType(TestASCompat);
		var found = false;
		for (node in (typeXml : Xml).elements()) {
			if (node.nodeName == "variable" && node.get("name") == "embeddedClass") {
				equals("Class", node.get("type"));
				found = true;
			}
		}
		isTrue(found);
		#end
	}

	function testToRadixUint() {
		var pixel:UInt = 0xFFFF8800;
		equals("ffff8800", ASCompat.toRadix(pixel, 16));
		equals("-7800", ASCompat.toRadix(-0x7800, 16));
		equals("0", ASCompat.toRadix(0, 16));
	}

	function testPushAll() {
		var v = new flash.Vector<Float>();
		v.push(0);
		equals(4, ASCompat.ASVector.pushAll(v, [1, 2, 3]));
		equals(3.0, v[3]);
		equals(6, ASCompat.ASVector.unshiftAll(v, [-2, -1]));
		equals(-2.0, v[0]);
		equals(-1.0, v[1]);
		var a:Array<Dynamic> = ["c"];
		equals(3, ASCompat.ASArray.unshiftAll(a, ["a", "b"]));
		equals("a b c", a.join(" "));
		equals(3, ASCompat.ASArray.pushAll(a, null));
		var indices = new flash.Vector<UInt>();
		ASCompat.ASVector.pushAll(indices, [1, 2, 3]);
		var big = ASCompat.ASVectorTools.filter(indices, function(item:UInt, index:Int, vector:flash.Vector<UInt>):Bool return item > 1);
		equals(2, big.length);
	}

	function testURIComponent() {
		equals("a%20b%2Bc", ASCompat.encodeURIComponent("a b+c"));
		equals("a b+c", ASCompat.decodeURIComponent("a%20b+c"));
		equals("atlas.png", ASCompat.decodeURIComponent("atlas.png"));
	}

	function testProcessNull() {
		equals(0, ASCompat.processNull((null : Null<Int>)));
		equals(0, ASCompat.processNull((null : Null<UInt>)));

		equals(false, ASCompat.processNull((null : Null<Bool>)));

		floatEquals(0, ASCompat.processNull((null : Null<Float>)));

		var undefined = new ASDictionary<Int,Float>()[10];
		floatEquals(Math.NaN, ASCompat.processNull((undefined : Null<Float>)));
		equals(0, ASCompat.processNull(new ASDictionary<Int,Int>()[10]));
		equals(false, ASCompat.processNull(new ASDictionary<Int,Bool>()[10]));
		equals(null, ASCompat.processNull(new ASDictionary<Int,String>()[10]));
		var names = new ASDictionary<Int,String>();
		names[1] = "one";
		equals("one", ASCompat.processNull(names[1]));
		var flags = new ASDictionary<Int,Bool>();
		flags[1] = true;
		equals(true, ASCompat.processNull(flags[1]));
	}

	// As a converted catch (e:Error) reads what it caught: an Error is kept, any other value becomes one.
	function testAsErrorKeepsErrorsAndWrapsOtherValues() {
		var error = new flash.errors.Error("kept", 7);
		isTrue(error == ASCompat.asError(error));
		equals(null, ASCompat.asError(null));

		var wrapped = ASCompat.asError("Null Object Reference");
		isTrue(Std.isOfType(wrapped, flash.errors.Error));
		equals("Null Object Reference", wrapped.message);
		equals(0, wrapped.errorID);

		// On flash, haxe.Exception already is an Error, and reading its message through that type stalls the player.
		#if !flash
		var fromException = ASCompat.asError(new haxe.Exception("from haxe"));
		equals("from haxe", fromException.message);
		#end
	}

	// As a converted finally rethrows: run the finally body, then rethrow the same value.
	function testRethrowKeepingStackRethrowsTheSameValue() {
		if (!canCatchErrors()) {
			pass();
			return;
		}
		var error = new flash.errors.Error("thrown on purpose");
		var caught:Dynamic = null;
		try {
			try {
				throw error;
			} catch (e:Dynamic) {
				ASCompat.rethrowKeepingStack(e);
				throw e;
			}
		} catch (e:Dynamic) {
			caught = e;
		}
		equals(error, caught);
	}

	function testCoerceMatchesAvm2ImplicitCoercion() {
		var sprite = new flash.display.Sprite();
		equals(null, ASCompat.coerce(null, flash.display.Sprite));
		equals(null, ASCompat.coerce(new ASDictionary<String, ASAny>()["missing"], flash.display.Sprite));
		equals(sprite, ASCompat.coerce(sprite, flash.display.DisplayObject));
		var list:Array<Dynamic> = [1];
		equals(list, ASCompat.coerce(list, Array));
		if (canCatchErrors()) {
			raises(() -> ASCompat.coerce(sprite, flash.display.MovieClip), flash.errors.TypeError);
			raises(() -> ASCompat.coerce("text", flash.display.Sprite), flash.errors.TypeError);
			raises(() -> ASCompat.coerce({}, Array), flash.errors.TypeError);
		}
	}

	function testCoerceFunctionMatchesAvm2ImplicitCoercion() {
		var f = function():Int return 1;
		equals(null, ASCompat.coerceFunction(null));
		equals(null, ASCompat.coerceFunction(new ASDictionary<String, ASAny>()["missing"]));
		isTrue(ASCompat.coerceFunction(f) == f);
		if (canCatchErrors()) {
			raises(() -> ASCompat.coerceFunction("text"), flash.errors.TypeError);
		}
	}

	// Haxe's flash catch normalizes getStackTrace(), which is null outside debug players (and in Ruffle).
	// https://github.com/HaxeFoundation/haxe/pull/13064
	static function canCatchErrors():Bool {
		#if flash
		return new flash.errors.Error().getStackTrace() != null;
		#else
		return true;
		#end
	}

	function testFloatToIntMatchesAs3Int() {
		equals(3, ASCompat.floatToInt(3.9));
		equals(-3, ASCompat.floatToInt(-3.9));
		equals(2147483647, ASCompat.floatToInt(2147483647.5));
		equals(-2147483648, ASCompat.floatToInt(-2147483648.0));
		equals(0, ASCompat.floatToInt(Math.NaN));
		equals(0, ASCompat.floatToInt(Math.POSITIVE_INFINITY));
		equals(0, ASCompat.floatToInt(Math.NEGATIVE_INFINITY));
		equals(-2147483648, ASCompat.floatToInt(2147483648.0));
		equals(-1294967296, ASCompat.floatToInt(3000000000.0));
		equals(1, ASCompat.floatToInt(4294967297.5));
		equals(-1, ASCompat.floatToInt(-4294967297.5));
		equals(0, ASCompat.toInt("abc"));
		equals(-1294967296, ASCompat.toInt("3000000000"));
	}

	function testToNumberReadsHexStrings() {
		floatEquals(52224, ASCompat.toNumber("0x00cc00"));
		floatEquals(12517631, ASCompat.toNumber(" 0XBF00FF "));
		floatEquals(4294967295, ASCompat.toNumber("0xFFFFFFFF"));
		equals(1880064, ASCompat.toInt("0x1CB000"));
		floatEquals(Math.NaN, ASCompat.toNumber("0x"));
		floatEquals(Math.NaN, ASCompat.toNumber("0x1g"));
	}

	function testAsBoolHelpersMatchAs3Boolean() {
		isFalse(ASCompat.stringAsBool(null));
		isFalse(ASCompat.stringAsBool(""));
		isTrue(ASCompat.stringAsBool("0"));
		isFalse(ASCompat.floatAsBool(0));
		isFalse(ASCompat.floatAsBool(Math.NaN));
		isTrue(ASCompat.floatAsBool(-0.5));
		isFalse(ASCompat.intAsBool(0));
		isTrue(ASCompat.intAsBool(-3));
		isFalse(ASCompat.intAsBool((null : Null<Int>)));
	}

	function testASObjectBracketGetKeepsFunctionIdentity() {
		var obj:ASObject = new ASObject();
		var callCount = 0;
		var f = function():Void {
			callCount++;
		};
		obj["listener"] = f;

		var fromIndex = ASCompat.asFunction(obj["listener"]);
		isTrue(fromIndex == f);
		fromIndex();
		equals(1, callCount);
	}

	function testSetPropertyIsEnumerableIsSafeToCall() {
		var obj:ASObject = new ASObject();
		obj["alias"] = 1;
		obj.setPropertyIsEnumerable("alias", false);
		equals(1, obj["alias"]);
	}

	function testIsAnyVector() {
		isTrue(ASCompat.isVector(new flash.Vector<String>(), (_:ASAny)));
	}

	function testVectorSpliceInsert() {
		var v = new flash.Vector<Int>();
		v.push(1);
		v.push(2);
		v.push(3);

		var removed = ASCompat.vectorSplice(v, 1, 1, [9, 8]);
		equals(1, removed.length);
		equals(2, removed[0]);
		equals(4, v.length);
		equals(1, v[0]);
		equals(9, v[1]);
		equals(8, v[2]);
		equals(3, v[3]);
	}

	function testArraySortWithOptions() {
		var values = [3, 1, 2];
		ASCompat.ASArray.sortWithOptions(values, ASCompat.ASArray.NUMERIC | ASCompat.ASArray.DESCENDING);
		equals(3, values[0]);
		equals(2, values[1]);
		equals(1, values[2]);
	}

	function testArraySortOn() {
		var values = [{n: "b"}, {n: "A"}, {n: "c"}];
		ASCompat.ASArray.sortOn(values, "n", ASCompat.ASArray.CASEINSENSITIVE);
		equals("A", values[0].n);
		equals("b", values[1].n);
		equals("c", values[2].n);
	}

	function testArraySortOnMulti() {
		var values = [
			{a: 1, b: 2},
			{a: 1, b: 1},
			{a: 0, b: 5}
		];
		ASCompat.ASArray.sortOn(values, ["a", "b"], [ASCompat.ASArray.NUMERIC, ASCompat.ASArray.NUMERIC | ASCompat.ASArray.DESCENDING]);
		equals(0, values[0].a);
		equals(2, values[1].b);
		equals(1, values[2].b);
	}

	function testArraySortReturnIndexed() {
		var values = ["b", "a", "c"];
		var indices:Array<Int> = cast ASCompat.ASArray.sortWithOptions(values, ASCompat.ASArray.RETURNINDEXEDARRAY);
		equals("b", values[0]);
		equals(1, indices[0]);
		equals(0, indices[1]);
		equals(2, indices[2]);
	}

	function testArraySortMethodClosureKeepsThis() {
		var owner = new TestASCompatComparatorOwner(5);
		var values = [3, 1, 2];
		var cmp:Dynamic = owner.compareInts;
		ASCompat.ASArray.sort(values, cmp);
		equals(1, values[0]);
		equals(2, values[1]);
		equals(3, values[2]);
		isTrue(owner.calls > 0);
	}

	function testVectorSortMethodClosureKeepsThis() {
		var owner = new TestASCompatComparatorOwner(9);
		var values = new flash.Vector<Int>();
		values.push(4);
		values.push(1);
		values.push(3);
		var cmp:Dynamic = owner.compareInts;
		ASCompat.ASVector.sort(values, cmp);
		equals(1, values[0]);
		equals(3, values[1]);
		equals(4, values[2]);
		isTrue(owner.calls > 0);
	}

	function testArrayEveryAndForEach() {
		var values = [1, 2, 3];
		isTrue(ASCompat.ASArray.every(values, (value, index, array) -> value == index + 1 && array == values));
		isFalse(ASCompat.ASArray.every(values, (value, index, array) -> value < 3));
		var seen = [];
		ASCompat.ASArray.forEach(values, (value, index, array) -> seen.push(value * 10 + index));
		same([10, 21, 32], seen);
	}

	function testArrayFilter() {
		var values = [1, 2, 3, 4];
		same([2, 4], ASCompat.ASArray.filter(values, (value, index, array) -> index % 2 == 1 && array == values));
		same([1, 2, 3, 4], values);
		var ctx = new TestASCompatSumCtx();
		same([2], ASCompat.ASArray.filter(values, ctx.test, ctx));
		equals(10, ctx.sum);
	}

	function testArrayCallbackTypesItsItem() {
		var words:Array<Dynamic> = ["a", "bb", "ccc"];
		same(["bb", "ccc"], ASCompat.ASArray.filter(words, function(item:String, index:Int, array:Array<Dynamic>):Bool return item.length > 1));
		same([1, 3, 5], ASCompat.ASArray.map(words, function(item:String, index:Int, array:Array<Dynamic>):Int return item.length + index));
		isTrue(ASCompat.ASArray.every(words, function(item:String, index:Int, array:Array<Dynamic>):Bool return item.length > 0));
		isTrue(ASCompat.ASArray.some(words, function(item:String, index:Int, array:Array<Dynamic>):Bool return item.length > 2));
		var initials = "";
		ASCompat.ASArray.forEach(words, function(item:String, index:Int, array:Array<Dynamic>):Void initials += item.charAt(0));
		equals("abc", initials);
	}

	function testOrAndValueEvaluateOnce() {
		var calls = [];
		function pick(value:String):String {
			calls.push(value);
			return value;
		}
		equals("a", ASCompat.orValue(pick("a"), pick("b")));
		equals("c", ASCompat.orValue(pick(""), pick("c")));
		equals("", ASCompat.andValue(pick(""), pick("d")));
		equals("f", ASCompat.andValue(pick("e"), pick("f")));
		same(["a", "", "c", "", "e", "f"], calls);
	}

	function testUintLimits() {
		var max:UInt = ASCompat.MAX_UINT;
		equals(4294967295.0, (max : Float));
		equals(0.0, (ASCompat.MIN_UINT : Float));
	}

	function testArrayReverseMapSomeSort() {
		var reversed = [1, 2, 3];
		var reversedResult = ASCompat.ASArray.reverse(reversed);
		isTrue(reversedResult == reversed);
		equals(3, reversed[0]);
		equals(1, reversed[2]);

		var values = [1, 2, 3];
		var ctx = new TestASCompatSumCtx();
		var found = ASCompat.ASArray.some(values, ctx.test, ctx);
		isTrue(found);
		equals(3, ctx.sum);

		var mapped = ASCompat.ASArray.map(values, function(value:Int, index:Int, array:Array<Int>):Int {
			return value * 2;
		});
		equals(3, mapped.length);
		equals(2, mapped[0]);
		equals(6, mapped[2]);

		var sortable = [3, 1, 2];
		ASCompat.ASArray.sort(sortable, function(a:Int, b:Int):Dynamic {
			return (a > b) ? 1.0 : -1.0;
		});
		equals(1, sortable[0]);
		equals(3, sortable[2]);
	}

	function testArrayForEach() {
		var values = [1, 2, 3];
		var sum = 0;
		ASCompat.ASArray.forEach(values, function(value:Int, index:Int, array:Array<Int>):Void {
			sum += value;
			equals(value, array[index]);
		});
		equals(6, sum);
	}

	function testIterateDynamicValuesOnPlainObject() {
		var values:ASObject = cast {a: 1, b: 2, c: 3};
		var sum = 0;
		for (value in ASCompat.iterateDynamicValues(values)) {
			sum += ASCompat.toInt(value);
		}
		equals(6, sum);
	}

	function testIterateDynamicValuesOnArrayTypedAsObject() {
		var values:ASObject = cast ([2, 4, 6] : Dynamic);
		var items = [for (value in ASCompat.iterateDynamicValues(values)) ASCompat.toInt(value)];
		equals(3, items.length);
		equals(2, items[0]);
		equals(4, items[1]);
		equals(6, items[2]);
	}

	function testDynGetIndexOnArrayTypedAsObject() {
		var values:ASObject = cast ([5, 10, 15] : Dynamic);
		equals(10, ASCompat.toInt(ASCompat.dynGetIndex(values, 1)));
		equals(15, ASCompat.toInt(ASCompat.dynGetIndex(values, "2")));
	}

	function testDynGetIndexFallsBackToObjectProperties() {
		var values:ASObject = cast {a: 4, "0": 9};
		equals(4, ASCompat.toInt(ASCompat.dynGetIndex(values, "a")));
		equals(9, ASCompat.toInt(ASCompat.dynGetIndex(values, 0)));
	}

	function testJsonParsedNativeArraysViaASObject() {
		var data:ASObject = cast haxe.Json.parse('{"arr":[{"x":1},{"x":2}]}');

		equals(2, ASCompat.toInt(data.arr.length));
		equals(1, ASCompat.toInt(data.arr[0].x));
		equals(2, ASCompat.toInt(data.arr[1].x));

		data.arr[0] = cast {x: 5};
		equals(5, ASCompat.toInt(data.arr[0].x));
	}

	function testArrayPushUnshiftMultiple() {
		var items = [1];
		var len = ASCompat.ASArray.pushMultiple(items, 2, 3, 4);
		equals(4, len);
		equals(4, items[3]);

		len = ASCompat.ASArray.unshiftMultiple(items, -1, -2);
		equals(6, len);
		equals(-1, items[0]);
		equals(-2, items[1]);
	}

	function testArraySpliceHelpers() {
		var items = [1, 2, 3, 4];
		var newLen = ASCompat.arraySetLength(items, 2);
		equals(2, newLen);
		equals(2, items.length);

		items = [1, 2, 3, 4];
		var removedAll = ASCompat.arraySpliceAll(items, 2);
		equals(2, removedAll.length);
		equals(3, removedAll[0]);
		equals(2, items.length);

		items = [1, 2, 3];
		var removed = ASCompat.arraySplice(items, 1, 1, [9, 8]);
		equals(1, removed.length);
		equals(2, removed[0]);
		equals(4, items.length);
		equals(1, items[0]);
		equals(9, items[1]);
		equals(8, items[2]);
		equals(3, items[3]);
	}

	function testVectorCompatHelpers() {
		var v = new flash.Vector<Int>();
		v.push(1);
		v.push(2);
		v.push(3);

		ASCompat.ASVector.reverse(v);
		equals(3, v[0]);
		equals(1, v[2]);

		var mapped = ASCompat.ASVector.map(v, function(value:Int, index:Int, vector:flash.Vector<Int>):Int {
			return value + 1;
		});
		equals(3, mapped.length);
		equals(4, mapped[0]);
		equals(2, mapped[2]);

		ASCompat.ASVector.sort(v, function(a:Int, b:Int):Dynamic {
			return (a > b) ? 1.0 : -1.0;
		});
		equals(1, v[0]);
		equals(3, v[2]);
	}

	function testVectorForEach() {
		var v = new flash.Vector<Int>();
		v.push(1);
		v.push(2);
		v.push(3);

		var sum = 0;
		ASCompat.ASVector.forEach(v, function(value:Int, index:Int, vector:flash.Vector<Int>):Void {
			sum += value;
			equals(value, vector[index]);
		});
		equals(6, sum);
	}

	function testArrayDynamicPreservesObjectFields() {
		var values:Array<Dynamic> = [];
		var weapon:ASObject = new ASObject();
		ASCompat.setProperty(weapon, "type", 16003);
		ASCompat.setProperty(weapon, "rarity", 4);
		values.push(weapon);

		equals(16003, ASCompat.toInt(ASCompat.getProperty(values[0], "type")));
		equals(4, ASCompat.toInt(ASCompat.getProperty(values[0], "rarity")));
	}

	function testFilterXmlList() {
		var x = new compat.XML('<root><a id="1"/><b/><a id="2"/></root>');
		var list = x.children();
		var filtered = ASCompat.filterXmlList(list, function(node) return node.name() == "a");
		equals('<a id="1"/>\n<a id="2"/>', filtered.toXMLString());
	}

	function testXmlToList() {
		var x = new compat.XML("<root/>");
		var list = ASCompat.xmlToList(x);
		equals("<root/>", list.toXMLString());
	}

	function testTextFieldGetXMLText() {
		var field = new flash.text.TextField();
		field.text = "abcd";
		#if flash
		var xml = ASCompat.textFieldGetXMLText(field);
		isTrue(xml.indexOf("abcd") != -1);
		#else
		equals("bc", ASCompat.textFieldGetXMLText(field, 1, 3));
		#end
	}

	function testSetIntervalAndTimeoutWithoutExtraArgs() {
		var ranInterval = false;
		var intervalId = ASCompat.setInterval(function() {
			ranInterval = true;
		}, 1000);
		isTrue(intervalId > 0);
		ASCompat.clearInterval(intervalId);
		isFalse(ranInterval);

		var ranTimeout = false;
		var timeoutId = ASCompat.setTimeout(function() {
			ranTimeout = true;
		}, 1000);
		isTrue(timeoutId > 0);
		ASCompat.clearTimeout(timeoutId);
		isFalse(ranTimeout);
	}

	function testPauseForGCIfCollectionImminent() {
		ASCompat.pauseForGCIfCollectionImminent();
		ASCompat.pauseForGCIfCollectionImminent(0.5);
		ASCompat.pauseForGCIfCollectionImminent(-1);
		ASCompat.pauseForGCIfCollectionImminent(2);
		pass();
	}

	function testTypeof() {
		equals("function", ASCompat.typeof(function() {}));
		equals("number", ASCompat.typeof(1));
		equals("boolean", ASCompat.typeof(true));
		equals("string", ASCompat.typeof("test"));
		equals("object", ASCompat.typeof(null));
	}

	function testDescribeTypeBasicContract() {
		var info = ASCompat.describeType(new TestASCompatDescribeTarget());
		equals("type", info.name());
		equals("false", info.attribute("isStatic"));
		isTrue(info.attribute("name").length > 0);

		var classInfo = ASCompat.describeType(TestASCompatDescribeTarget);
		equals("type", classInfo.name());
		equals("true", classInfo.attribute("isStatic"));
		isTrue(classInfo.child("factory").length() == 1);
	}

	#if !flash
	function testDescribeTypeNonFlashMembers() {
		var dynamicObj:ASObject = {
			count: 3,
			run: function() return 1
		};
		var dynamicInfo = ASCompat.describeType(dynamicObj);
		equals("true", dynamicInfo.attribute("isDynamic"));
		isTrue(xmlListHasNodeWithName(dynamicInfo.child("variable"), "count"));
		isTrue(xmlListHasNodeWithName(dynamicInfo.child("method"), "run"));

		var info = ASCompat.describeType(new TestASCompatDescribeTarget());
		isTrue(xmlListHasNodeWithName(info.child("accessor"), "readOnly"));
		isTrue(xmlListHasNodeWithName(info.child("accessor"), "readWrite"));
		isTrue(info.child("extendsClass").length() >= 1);
	}
	#end

	function testAsOperator() {
		equals("test", ASCompat.asString("test"));
		equals(null, ASCompat.asString(123));
		equals(null, ASCompat.asString(function() {}));

		equals(123, ASCompat.asInt(123));
		equals(null, ASCompat.asInt(123.4));
		equals(null, ASCompat.asInt("123"));

		equals(123, ASCompat.asUint(123));
		equals(null, ASCompat.asUint(-1));
		equals(null, ASCompat.asUint(123.4));
		// AS3: failed `as uint` is null, and null != uint(0) is true.
		var asUintFailed:Any = "1";
		var zeroUInt:UInt = 0;
		var oneUInt:UInt = 1;
		isTrue(ASCompat.asUint(asUintFailed) != zeroUInt);
		isTrue(ASCompat.asUint(asUintFailed) != oneUInt);
		isFalse(ASCompat.asUint(0) != zeroUInt);
		isFalse(ASCompat.asUint(1) != oneUInt);
		equals(0, (ASCompat.asUint(asUintFailed) : UInt));
		equals(1, (ASCompat.asUint(1) : UInt));
		var asUintFailedString:String = "1";
		isTrue(ASCompat.asUint(asUintFailedString) != zeroUInt);

		equals(123.4, ASCompat.asNumber(123.4));
		equals(123, ASCompat.asNumber(123));
		equals(null, ASCompat.asNumber("123.4"));
		isTrue(ASCompat.asNumber("123.4") != 0);
		isTrue(ASCompat.asNumber("123.4") != (0 : UInt));
		floatEquals(0, (ASCompat.asNumber("123.4") : Float));

		equals(true, ASCompat.asBool(true));
		equals(false, ASCompat.asBool(false));
		equals(null, ASCompat.asBool(1));
		isTrue(ASCompat.asBool(1) != false);
		isTrue(ASCompat.asBool("true") != false);
		isFalse(ASCompat.asBool(false) != false);
		equals(false, (ASCompat.asBool(1) : Bool));

		var xml = new compat.XML("<root/>");
		equals(xml, ASCompat.asXML(xml));
		equals(null, ASCompat.asXML("test"));

		var xmlList = xml.children();
		equals(xmlList, ASCompat.asXMLList(xmlList));
		equals(null, ASCompat.asXMLList(xml));
	}

	function testUndefinedSentinelCoercions() {
		var undef:Dynamic =
		#if js
		js.Syntax.code("undefined");
		#elseif flash
		untyped __global__["undefined"];
		#else
		ASCompat.UNDEFINED;
		#end

		#if !flash
		isTrue(ASCompat.isUndefinedValue(undef));
		#end
		isFalse(ASCompat.toBool(undef));
		equals(0, ASCompat.toInt(undef));
		floatEquals(Math.NaN, ASCompat.toNumber(undef));
		equals("undefined", ASCompat.toString(undef));
		equals("undefined", ASCompat.typeof(undef));
	}

	function testDictionaryLookupNullComparisons() {
		var dict:ASDictionary<Dynamic, Dynamic> = new ASDictionary<Dynamic, Dynamic>();
		var key = "missing";

		isTrue(ASCompat.dictionaryLookupEqNull(dict, key));
		isFalse(ASCompat.dictionaryLookupNeNull(dict, key));

		dict[key] = null;
		isTrue(ASCompat.dictionaryLookupEqNull(dict, key));
		isFalse(ASCompat.dictionaryLookupNeNull(dict, key));

		dict[key] = 123;
		isFalse(ASCompat.dictionaryLookupEqNull(dict, key));
		isTrue(ASCompat.dictionaryLookupNeNull(dict, key));

		// An object key of a dictionary typed with object keys
		var objects:ASDictionary<ASAny, ASAny> = new ASDictionary<ASAny, ASAny>(true);
		var objectKey = new TestASCompatLookupKey();
		isTrue(ASCompat.dictionaryLookupEqNull(objects, objectKey));
		objects[objectKey] = 1;
		isFalse(ASCompat.dictionaryLookupEqNull(objects, objectKey));
		isTrue(ASCompat.dictionaryLookupNeNull(objects, objectKey));
		isTrue(ASCompat.dictionaryLookupEqNull(objects, new TestASCompatLookupKey()));
	}

	function testDeleteDictionaryEntry() {
		// delete on a Dictionary held in an untyped variable (ASCompat.deleteProperty)
		var dict:ASDictionary<ASAny, ASAny> = new ASDictionary<ASAny, ASAny>();
		var objectKey = new TestASCompatLookupKey();
		dict[objectKey] = 1;
		dict["name"] = 2;
		var held:Dynamic = dict;
		isTrue(ASCompat.deleteProperty(held, objectKey));
		isFalse(dict.exists(objectKey));
		isTrue(ASCompat.deleteProperty(held, "name"));
		isFalse(dict.exists("name"));
	}

	function testUntypedDictionaryPrimitiveKeys() {
		// Primitive keys set through a typed Dictionary, then read through an untyped variable
		// (for-in, for each, [], hasOwnProperty), as code compiled with Haxe does with its own maps
		var dict:ASDictionary<ASAny, ASAny> = new ASDictionary<ASAny, ASAny>();
		var objectKey = new TestASCompatLookupKey();
		dict[12] = "twelve";
		dict["name"] = "string";
		dict[objectKey] = "object";
		var held:ASAny = dict;
		var keys = [for (k in held.___keys()) Std.string(k)];
		keys.sort(Reflect.compare);
		equals(3, keys.length);
		isTrue(keys.contains("12"));
		isTrue(keys.contains("name"));
		var values = [for (v in held) Std.string(v)];
		values.sort(Reflect.compare);
		equals("object,string,twelve", values.join(","));
		equals("twelve", Std.string(held[12]));
		equals("object", Std.string(held[objectKey]));
		isTrue(held.hasOwnProperty("12"));
		isFalse(held.hasOwnProperty("13"));
		held[13] = "thirteen";
		equals("thirteen", Std.string(dict[13]));
	}

	function testCallNumberMethod() {
		// toFixed and co on an untyped value: a Number, or an object with its own method
		var n:Dynamic = 1.25;
		equals("1.3", ASCompat.callNumberMethod(n, "toFixed", 1));
		var i:Dynamic = 7;
		equals("7.00", ASCompat.callNumberMethod(i, "toFixed", 2));
		equals("own 3", ASCompat.callNumberMethod(new TestASCompatToFixedOwner(), "toFixed", 3));
	}

	function testObjectIndexAccess() {
		// [] on an Object-typed value holding an Array or a Dictionary: an index or a key, not a field
		var array:ASObject = [10, 20];
		equals(20, ASCompat.toInt(array["1"]));
		array["0"] = 11;
		equals(11, ASCompat.toInt(array[0]));
		var dict:ASDictionary<ASAny, ASAny> = new ASDictionary<ASAny, ASAny>();
		var key = new TestASCompatLookupKey();
		var held:ASObject = dict;
		held[key] = "object";
		held[5] = "five";
		equals("object", Std.string(dict[key]));
		equals("five", Std.string(held[5]));
		var plain:ASObject = {name: "field"};
		equals("field", Std.string(plain["name"]));
		plain["other"] = 2;
		equals(2, ASCompat.toInt(plain.other));
	}

	function testUntypedVectorIteration() {
		// for each and for-in on an untyped Vector: its elements and indices, not its fields
		var vector = new flash.Vector<String>();
		vector.push("a");
		vector.push("b");
		var held:ASAny = vector;
		equals("a,b", [for (v in held) Std.string(v)].join(","));
		equals("0,1", [for (k in held.___keys()) Std.string(k)].join(","));
	}

	function testUndefinedCheckDoesNotStringify() {
		// testing a value for undefined must not convert it to a string (a whole map, for a Dictionary)
		var calls = 0;
		var value:Dynamic = {toString: function() {
			calls++;
			return "counted";
		}};
		isFalse(ASCompat.isUndefinedValue(value));
		isFalse(ASCompat.isUndefinedValue(new haxe.ds.StringMap<Int>()));
		equals(0, calls);
		#if !(js || flash)
		// there, undefined is a value of its own, told apart by its type: a string with the same text is
		// not undefined (a comparison of string forms said it was)
		isFalse(ASCompat.isUndefinedValue(Std.string(ASCompat.UNDEFINED)));
		isTrue(ASCompat.isUndefinedValue(ASCompat.UNDEFINED));
		equals("undefined", ASCompat.toString(ASCompat.UNDEFINED));
		#end
	}

	function testObjectUndefinedEqualsNull() {
		// an Object-typed missing Dictionary entry (undefined) equals null, as in AS3
		var tables = new ASDictionary<ASAny, ASAny>();
		var table:ASObject = tables[new TestASCompatLookupKey()];
		isTrue(table == null);
		isFalse(table != null);
		var found:ASObject = {};
		isFalse(found == null);
	}

	function testMapItemForNullComparisons() {
		var store = new haxe.ds.StringMap<Dynamic>();
		var fakeMap:Dynamic = {
			hasKey: function(key:Dynamic):Bool {
				return store.exists(Std.string(key));
			},
			itemFor: function(key:Dynamic):Dynamic {
				return store.get(Std.string(key));
			}
		};

		isTrue(ASCompat.mapItemForEqNull(fakeMap, "k"));
		isFalse(ASCompat.mapItemForNeNull(fakeMap, "k"));

		store.set("k", null);
		isTrue(ASCompat.mapItemForEqNull(fakeMap, "k"));
		isFalse(ASCompat.mapItemForNeNull(fakeMap, "k"));

		store.set("k", 7);
		isFalse(ASCompat.mapItemForEqNull(fakeMap, "k"));
		isTrue(ASCompat.mapItemForNeNull(fakeMap, "k"));
	}

	function testIsByteArray() {
		var bytes = new flash.utils.ByteArray();
		isTrue(ASCompat.isByteArray(bytes));
		isFalse(ASCompat.isByteArray("test"));
		isFalse(ASCompat.isByteArray(null));
	}

	function testAsByteArray() {
		var bytes = new flash.utils.ByteArray();
		equals(bytes, ASCompat.asByteArray(bytes));
		equals(null, ASCompat.asByteArray("test"));
		equals(null, ASCompat.asByteArray(null));
	}

	function testRestToArray() {
		var empty = ASCompat.restToArray(null);
		equals(0, empty.length);

		var arr = [1, 2];
		var fromArray = ASCompat.restToArray(arr);
		equals(2, fromArray.length);
		equals(1, fromArray[0]);
		equals(2, fromArray[1]);

		var fromToArray = ASCompat.restToArray({
			toArray: function() return [3, 4]
		});
		equals(2, fromToArray.length);
		equals(3, fromToArray[0]);
		equals(4, fromToArray[1]);

		var fromScalar = ASCompat.restToArray(5);
		equals(1, fromScalar.length);
		equals(5, fromScalar[0]);
	}

	function testUrlLoaderHelpers() {
		var dataLoader = {data: "hello"};
		equals(5, ASCompat.urlLoaderBytesAvailable(dataLoader));
		equals("hel", ASCompat.urlLoaderReadUTFBytes(dataLoader, 3));
		equals("hello", ASCompat.urlLoaderReadUTFBytes(dataLoader, 20));

		var streamLike = {
			bytesAvailable: 4,
			readUTFBytes: function(length:Int) return "abcd".substr(0, length)
		};
		equals(4, ASCompat.urlLoaderBytesAvailable(streamLike));
		equals("ab", ASCompat.urlLoaderReadUTFBytes(streamLike, 2));
	}

	function testToString() {
		equals("123", ASCompat.toString(123));
		equals("true", ASCompat.toString(true));
		equals("null", ASCompat.toString(null));
	}

	function testGetQualifiedClassName() {
		equals("int", ASCompat.getQualifiedClassName(123));
		equals("Number", ASCompat.getQualifiedClassName(123.5));
		equals("Boolean", ASCompat.getQualifiedClassName(true));
		equals("String", ASCompat.getQualifiedClassName("test"));
		equals("Array", ASCompat.getQualifiedClassName([1, 2, 3]));
		equals("null", ASCompat.getQualifiedClassName(null));
		// AS3 class paths: package::Name, the flash API under flash. on every target
		equals("flash.geom::Point", ASCompat.getQualifiedClassName(new flash.geom.Point()));
		equals("flash.geom::Point", ASCompat.getQualifiedClassName(flash.geom.Point));
		equals("TestASCompatLookupKey", ASCompat.getQualifiedClassName(new TestASCompatLookupKey()).split("::").pop());
		equals("haxe.ds::StringMap", ASCompat.getQualifiedClassName(new haxe.ds.StringMap<Int>()));
	}

	function testGetQualifiedClassNameOfSwfSymbol() {
		// a SWF symbol without a class of its own is a MovieClip with the symbol on its timeline (swf
		// library): it is named by its linkage, as in flash; other MovieClips stay flash.display::MovieClip
		#if !flash
		var clip = new flash.display.MovieClip();
		equals("flash.display::MovieClip", ASCompat.getQualifiedClassName(clip));
		@:privateAccess clip.__timeline = new TestASCompatSymbolTimeline("ui.hud::UI_teamloot_rare".split("::").join("."));
		equals("ui.hud::UI_teamloot_rare", ASCompat.getQualifiedClassName(clip));
		@:privateAccess clip.__timeline = new TestASCompatSymbolTimeline("UI_avatar");
		equals("UI_avatar", ASCompat.getQualifiedClassName(clip));
		#else
		pass("flash names SWF symbols itself");
		#end
	}

	function testGetDefinitionByName() {
		equals(flash.geom.Point, ASCompat.getDefinitionByName("flash.geom::Point"));
		equals(flash.geom.Point, ASCompat.getDefinitionByName("flash.geom.Point"));
		equals(flash.geom.Point, ASCompat.getDefinitionByName(ASCompat.getQualifiedClassName(new flash.geom.Point())));
		#if !flash
		// an unknown class throws, as in flash (where the call is flash's own)
		raises(() -> ASCompat.getDefinitionByName("no.such::Class"));
		#end
	}

	function testShowRedrawRegions() {
		ASCompat.showRedrawRegions(false, 0);
		pass();
	}

	function testToNumberField() {
		// Test with existing field - should return the numeric value
		var obj:ASObject = {value: 42};
		floatEquals(42, ASCompat.toNumberField(obj, "value"));

		// Test with existing field "length" on an array
		var arr:Array<Int> = [1, 2, 3];
		floatEquals(3, ASCompat.toNumberField(arr, "length"));

		// Test with non-existing field - should return NaN (not 0)
		floatEquals(Math.NaN, ASCompat.toNumberField(obj, "nonExistent"));

		// Test with null object - should return NaN
		var nullObj:ASObject = null;
		floatEquals(Math.NaN, ASCompat.toNumberField(nullObj, "value"));

		// Test with undefined-like scenario (field access on object without the field)
		var emptyObj:ASObject = {};
		floatEquals(Math.NaN, ASCompat.toNumberField(emptyObj, "missingField"));

		// Test comparison behavior: NaN <= 0 should be false, not true
		// This is the key difference: toNumberField returns NaN for missing fields,
		// while toNumber would return 0 for null
		var result = ASCompat.toNumberField(emptyObj, "length") <= 0;
		isFalse(result);
	}

	function testDynamicPropertyOnMovieClip() {
		var target = new flash.display.MovieClip();
		isFalse(ASCompat.hasProperty(target, "extra"));

		ASCompat.setProperty(target, "extra", 42);
		equals(42, ASCompat.getProperty(target, "extra"));
		isTrue(ASCompat.hasProperty(target, "extra"));

		ASCompat.setProperty(target, "extra", null);
		equals(null, ASCompat.getProperty(target, "extra"));
		isTrue(ASCompat.hasProperty(target, "extra"));

		isTrue(ASCompat.deleteProperty(target, "extra"));
		equals(null, ASCompat.getProperty(target, "extra"));
		isFalse(ASCompat.hasProperty(target, "extra"));

		ASCompat.setProperty(target, "name", "renamed");
		equals("renamed", target.name);
	}

	function testHasPropertyRealMemberIsConsistentAcrossTargets() {
		var clip = new TestASCompatHasPropertyMemberClip();
		isTrue(ASCompat.hasProperty(clip, "label"));
		isFalse(ASCompat.hasProperty(clip, "missing_label"));
	}

	function testHasPropertyMovieClipChildNameFallbackForChildOnly() {
		var root = new flash.display.MovieClip();
		var label = new flash.display.MovieClip();
		label.name = "label";
		root.addChild(label);

		// Realistic non-Flash scenario: timeline-like children are present by name
		// but not as reflected fields.
		isFalse(Reflect.hasField(root, "label"));
		isTrue(root.getChildByName("label") != null);

		#if flash
		// Flash keeps native behavior; the non-Flash fallback is intentionally disabled there.
		isFalse(ASCompat.hasProperty(root, "label"));
		#else
		isTrue(ASCompat.hasProperty(root, "label"));
		#end
		isFalse(ASCompat.hasProperty(root, "missing_label"));
	}

	function testGetPropertyPrefersNullGetterOverSameNamedChild() {
		var clip = new NullGetterClip();
		var child = new flash.display.MovieClip();
		child.name = "slot";
		clip.addChild(child);
		equals(null, ASCompat.getProperty(clip, "slot"));
	}

	function testGetPropertyMovieClipChildNameSurvivesDetach() {
		var source = new TestASCompatNamedTooltipSource();
		isTrue(ASCompat.getProperty(source.root, "tooltip") == source.tooltip);
		source.detachTooltip();
		isTrue(ASCompat.getProperty(source.root, "tooltip") == source.tooltip);
		isTrue(ASCompat.hasProperty(source.root, "tooltip"));
	}

	function testApplyBoundMethod() {
		var target = new TestASCompatApplyTarget();
		var pushed = ASCompatMacro.applyBoundMethod(target, "pushValues", [1, 2, 3]);
		equals(null, pushed);
		equals(3, target.values.length);
		equals(1, target.values[0]);
		equals(3, target.values[2]);

		var sum = ASCompatMacro.applyBoundMethod(target, "sum", [4, 5]);
		equals(9, sum);

		ASCompatMacro.applyBoundMethod(target, "touch", []);
		equals(1, target.touchCount);
	}

	function testApplyClosure() {
		var target = new TestASCompatApplyClosureTarget();
		var bound:Dynamic = target.addAndTrack;
		var plain:Dynamic = function(a:Int, b:Int):Int {
			return a * b;
		};

		var boundResult = ASCompatMacro.applyClosure(bound, [2, 3]);
		equals(10, boundResult);
		equals(1, target.callCount);
		equals(10, target.total);

		var touchResult = ASCompatMacro.applyClosure(target.touch, null);
		equals(null, touchResult);
		equals(2, target.callCount);

		var plainResult = ASCompatMacro.applyClosure(plain, [4, 5]);
		equals(20, plainResult);
	}

	function testDateApi() {
		var dTime = Date.fromTime(0);
		ASCompat.ASDate.setTime(dTime, 1234567);
		floatEquals(1234567, dTime.getTime());

		// getTime is in whole milliseconds, as in Flash: a native Date holds seconds as a Float
		var dWhole = Date.fromTime(0);
		ASCompat.ASDate.setTime(dWhole, 1794293946316.0);
		isTrue(ASCompat.ASDate.getTime(dWhole) == 1794293946316.0);
		var now = ASCompat.ASDate.getTime(Date.now());
		isTrue(now == Math.ffloor(now));
		var later = ASCompat.ASDate.getTime(Date.now());
		isTrue(later - now == Math.ffloor(later - now));

		var dFull = Date.fromTime(0);
		ASCompat.ASDate.setFullYear(dFull, 2020, 1, 2);
		#if (js || flash || python)
		var dFullExpected = Date.fromTime(0);
		untyped dFullExpected.setFullYear(2020, 1, 2);
		floatEquals(dFullExpected.getTime(), dFull.getTime());
		#else
		floatEquals(DateTools.makeUtc(2020, 1, 2, 0, 0, 0), dFull.getTime());
		#end

		var dMonth = Date.fromTime(0);
		ASCompat.ASDate.setMonth(dMonth, 5, 6);
		#if (js || flash || python)
		var dMonthExpected = Date.fromTime(0);
		untyped dMonthExpected.setMonth(5, 6);
		floatEquals(dMonthExpected.getTime(), dMonth.getTime());
		#else
		floatEquals(DateTools.makeUtc(1970, 5, 6, 0, 0, 0), dMonth.getTime());
		#end

		var dDate = Date.fromTime(0);
		ASCompat.ASDate.setDate(dDate, 7);
		#if (js || flash || python)
		var dDateExpected = Date.fromTime(0);
		untyped dDateExpected.setDate(7);
		floatEquals(dDateExpected.getTime(), dDate.getTime());
		#else
		floatEquals(DateTools.makeUtc(1970, 0, 7, 0, 0, 0), dDate.getTime());
		#end

		var dHours = Date.fromTime(0);
		ASCompat.ASDate.setHours(dHours, 8, 9, 10, 11);
		#if (js || flash || python)
		var dHoursExpected = Date.fromTime(0);
		untyped dHoursExpected.setHours(8, 9, 10, 11);
		floatEquals(dHoursExpected.getTime(), dHours.getTime());
		#else
		floatEquals(DateTools.makeUtc(1970, 0, 1, 8, 9, 10) + 11, dHours.getTime());
		#end

		var dMinutes = Date.fromTime(0);
		ASCompat.ASDate.setMinutes(dMinutes, 12, 13, 14);
		#if (js || flash || python)
		var dMinutesExpected = Date.fromTime(0);
		untyped dMinutesExpected.setMinutes(12, 13, 14);
		floatEquals(dMinutesExpected.getTime(), dMinutes.getTime());
		#else
		floatEquals(DateTools.makeUtc(1970, 0, 1, 0, 12, 13) + 14, dMinutes.getTime());
		#end

		var dSeconds = Date.fromTime(0);
		ASCompat.ASDate.setSeconds(dSeconds, 15, 16);
		#if (js || flash || python)
		var dSecondsExpected = Date.fromTime(0);
		untyped dSecondsExpected.setSeconds(15, 16);
		floatEquals(dSecondsExpected.getTime(), dSeconds.getTime());
		#else
		floatEquals(DateTools.makeUtc(1970, 0, 1, 0, 0, 15) + 16, dSeconds.getTime());
		#end

		var dMs = Date.fromTime(0);
		ASCompat.ASDate.setMilliseconds(dMs, 123);
		#if (js || flash || python)
		var dMsExpected = Date.fromTime(0);
		untyped dMsExpected.setMilliseconds(123);
		floatEquals(dMsExpected.getTime(), dMs.getTime());
		floatEquals(untyped dMsExpected.getMilliseconds(), ASCompat.ASDate.getMilliseconds(dMs));
		#else
		floatEquals(123, dMs.getTime());
		floatEquals(123, ASCompat.ASDate.getMilliseconds(dMs));
		#end

		var dUtcMs = Date.fromTime(0);
		#if (js || flash || python)
		untyped dUtcMs.setUTCMilliseconds(321);
		floatEquals(untyped dUtcMs.getUTCMilliseconds(), ASCompat.ASDate.getUTCMilliseconds(dUtcMs));
		#else
		ASCompat.ASDate.setUTCMilliseconds(dUtcMs, 321);
		floatEquals(321, ASCompat.ASDate.getUTCMilliseconds(dUtcMs));
		#end

		var utcValue = ASCompat.ASDate.UTC(2020, 0, 2, 3, 4, 5, 6);
		#if (js || flash || python)
		var utcExpected:Float = untyped Date.UTC(2020, 0, 2, 3, 4, 5, 6);
		floatEquals(utcExpected, utcValue);
		#else
		isTrue(utcValue >= 0 || utcValue <= 0);
		#end
	}

	// Tests for dynamic array methods (dyn*)
	function testDynPush() {
		var arr:Array<Int> = [];
		var len = ASCompat.dynPush(arr, 1);
		equals(1, len);
		equals(1, arr[0]);

		len = ASCompat.dynPush(arr, 2);
		equals(2, len);
		equals(2, arr[1]);
	}

	function testDynPushMultiple() {
		var arr:Array<Int> = [];
		var len = ASCompat.dynPushMultiple(arr, 1, [2, 3]);
		equals(3, len);
		equals(1, arr[0]);
		equals(2, arr[1]);
		equals(3, arr[2]);
	}

	function testDynPop() {
		var arr:Array<Int> = [1, 2, 3];
		var val = ASCompat.dynPop(arr);
		equals(3, val);
		equals(2, arr.length);
	}

	function testDynShift() {
		var arr:Array<Int> = [1, 2, 3];
		var val = ASCompat.dynShift(arr);
		equals(1, val);
		equals(2, arr.length);
		equals(2, arr[0]);
	}

	function testDynUnshift() {
		var arr:Array<Int> = [2, 3];
		var len = ASCompat.dynUnshift(arr, 1);
		equals(3, len);
		equals(1, arr[0]);
	}

	function testDynUnshiftMultiple() {
		var arr:Array<Int> = [3];
		var len = ASCompat.dynUnshiftMultiple(arr, 1, [2]);
		equals(3, len);
		equals(1, arr[0]);
		equals(2, arr[1]);
		equals(3, arr[2]);
	}

	function testDynReverse() {
		var arr:Array<Int> = [1, 2, 3];
		ASCompat.dynReverse(arr);
		equals(3, arr[0]);
		equals(1, arr[2]);
	}

	function testDynSplice() {
		var arr:Array<Int> = [1, 2, 3, 4, 5];
		var removed = ASCompat.dynSplice(arr, 1, 2);
		equals(2, removed.length);
		equals(3, arr.length);
		equals(1, arr[0]);
		equals(4, arr[1]);

		// Test with insertion
		arr = [1, 2, 3];
		removed = ASCompat.dynSplice(arr, 1, 1, [9, 8]);
		equals(1, removed.length);
		equals(4, arr.length);
		equals(1, arr[0]);
		equals(9, arr[1]);
		equals(8, arr[2]);
		equals(3, arr[3]);
	}

	function testDynConcat() {
		var arr:Array<Int> = [1, 2];
		var result:Array<Int> = ASCompat.dynConcat(arr, [3, 4]);
		equals(4, result.length);
		equals(1, result[0]);
		equals(4, result[3]);
		// Original array unchanged
		equals(2, arr.length);
	}

	function testDynJoin() {
		var arr:Array<Int> = [1, 2, 3];
		var str = ASCompat.dynJoin(arr, ",");
		equals("1,2,3", str);
	}

	function testDynSlice() {
		var arr:Array<Int> = [1, 2, 3, 4, 5];
		var result:Array<Int> = ASCompat.dynSlice(arr, 1, 3);
		equals(2, result.length);
		equals(2, result[0]);
		equals(3, result[1]);
	}

	function testHaxeMapStorageIteration() {
		var map = new haxe.ds.IntMap<String>();
		map.set(3, "c");
		map.set(1, "a");
		var storage:ASAny = ASCompat.haxeMapStorage(map);
		var pairs = [];
		var index = 0;
		while ((index = ASCompat.nextIndex(storage, index)) != 0) {
			pairs.push(ASCompat.nextName(storage, index) + "=" + ASCompat.nextValue(storage, index));
		}
		pairs.sort(Reflect.compare);
		equals("1=a,3=c", pairs.join(","));
		equals(0, ASCompat.nextIndex(ASCompat.haxeMapStorage(new haxe.ds.StringMap<Int>()), 0));
	}

	function testMissingDictionaryEntryEqualsNull() {
		var dictionary = new ASDictionary<ASAny, ASAny>();
		dictionary["present"] = 1;
		var missing:ASAny = dictionary["missing"];
		var present:ASAny = dictionary["present"];
		isTrue(missing == null);
		isFalse(missing != null);
		isFalse(present == null);
		isTrue(present != null);
	}

	function testUntypedDictionaryIteration() {
		var key1 = function() {};
		var key2 = {name: "two"};
		var dictionary = new ASDictionary<ASAny, ASAny>();
		dictionary[key1] = 1;
		dictionary[key2] = 2;
		var anyValue:ASAny = dictionary;
		var keys = 0;
		var sum = 0;
		for (k in anyValue.___keys()) {
			keys++;
			sum += dictionary[k];
		}
		equals(2, keys);
		equals(3, sum);
		var values = 0;
		for (v in anyValue) {
			values += v;
		}
		equals(3, values);
	}

	function testArrayConcat() {
		var a:Array<Dynamic> = [1];
		var runtimeArray:Dynamic = [2, 3];
		var one:Dynamic = {x: 4};
		var result = ASCompat.ASArray.concat(a, [runtimeArray, 5, one]);
		equals(5, result.length);
		equals(3, result[2]);
		equals(5, result[3]);
		equals(4, result[4].x);
		equals(1, a.length);
	}

	function testNextIndexOnObjectsAndArrays() {
		var array:Array<Dynamic> = ["x", "y"];
		equals(1, ASCompat.nextIndex(array, 0));
		equals(0, ASCompat.nextName(array, 1));
		equals("y", ASCompat.nextValue(array, 2));
		equals(0, ASCompat.nextIndex(array, 2));
		var object:Dynamic = {only: 5};
		equals("only", ASCompat.nextName(object, ASCompat.nextIndex(object, 0)));
		equals(5, ASCompat.nextValue(object, 1));
		equals(0, ASCompat.nextIndex(null, 0));
	}

	static function xmlListHasNodeWithName(nodes:compat.XMLList, expectedName:String):Bool {
		for (node in nodes) {
			if (node.attribute("name") == expectedName) {
				return true;
			}
		}
		return false;
	}
}

private class TestASCompatSumCtx {
	public var sum:Int = 0;

	public function new() {}

	public function test(value:Int, index:Int, array:Array<Int>):Bool {
		sum += value;
		return value == 2;
	}
}

private class TestASCompatDescribeBase {
	public var baseValue:Int = 10;

	public function new() {}

	public function baseMethod():Int {
		return baseValue;
	}
}

private class TestASCompatDescribeTarget extends TestASCompatDescribeBase {
	public static var staticValue:Int = 42;

	public var value:Int = 7;
	public var readOnly(get, never):Int;
	public var readWrite(get, set):Int;

	var _readWrite:Int = 0;

	public function new() {
		super();
	}

	function get_readOnly():Int {
		return value;
	}

	function get_readWrite():Int {
		return _readWrite;
	}

	function set_readWrite(v:Int):Int {
		_readWrite = v;
		return v;
	}

	public static function staticMethod():Int {
		return staticValue;
	}

	public function instanceMethod():Int {
		return value;
	}
}

private class TestASCompatApplyTarget {
	public var values:Array<Int> = [];
	public var touchCount:Int = 0;

	public function new() {}

	public function pushValues(...rest:Dynamic):Void {
		values = cast rest.toArray();
	}

	public function sum(a:Int, b:Int):Int {
		return a + b;
	}

	public function touch():Void {
		touchCount++;
	}
}

private class TestASCompatApplyClosureTarget {
	public var total:Int = 5;
	public var callCount:Int = 0;

	public function new() {}

	public function addAndTrack(a:Int, b:Int):Int {
		callCount++;
		total += a + b;
		return total;
	}

	public function touch():Void {
		callCount++;
	}
}

private class TestASCompatHasPropertyMemberClip extends flash.display.MovieClip {
	public var label:flash.display.MovieClip;

	public function new() {
		super();
		label = new flash.display.MovieClip();
		label.name = "label";
		addChild(label);
	}
}

private class TestASCompatNamedTooltipSource {
	public var root:flash.display.MovieClip;
	public var tooltip:flash.display.MovieClip;

	public function new() {
		#if flash
		root = new TestASCompatNamedChildClip();
		tooltip = cast root.tooltip;
		#else
		root = new flash.display.MovieClip();
		tooltip = new flash.display.MovieClip();
		tooltip.name = "tooltip";
		root.addChild(tooltip);
		#end
	}

	public function detachTooltip():Void {
		root.removeChild(tooltip);
	}
}

private class TestASCompatNamedChildClip extends flash.display.MovieClip {
	public var tooltip:flash.display.MovieClip;

	public function new() {
		super();
		tooltip = new flash.display.MovieClip();
		tooltip.name = "tooltip";
		addChild(tooltip);
	}
}

private class TestASCompatComparatorOwner {
	public var bias:Int;
	public var calls:Int = 0;

	public function new(bias:Int) {
		this.bias = bias;
	}

	public function compareInts(a:Int, b:Int):Int {
		calls++;
		return (a + bias) - (b + bias);
	}
}

private class NullGetterClip extends flash.display.MovieClip {
	public var slot(get, never):Dynamic;

	function get_slot():Dynamic {
		return null;
	}
}

private class TestASCompatLookupKey {
	public function new() {}
}

private class TestASCompatToFixedOwner {
	public function new() {}

	public function toFixed(digits:Int):String {
		return "own " + digits;
	}
}

#if !flash
private class TestASCompatSymbolTimeline extends flash.display.Timeline {
	var __symbol:Dynamic;

	public function new(className:String) {
		super();
		__symbol = {className: className};
	}
}
#end

