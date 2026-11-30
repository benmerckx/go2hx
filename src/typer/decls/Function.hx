package typer.decls;

import haxe.macro.Expr.Metadata;

typedef IntermediateFunctionType = {
	name:String,
	returnTypes:Array<GoType>,
	params:GoAst.FieldList,
	returnNamed:Bool,
	returnNames:Array<String>,
	patchName:String,
	// recv
	varName:String,
	varType:GoType,
	varCT:GoType->ComplexType,
	typeParams:GoAst.FieldList,
	?instances:Array<Array<GoAst.ExprType>>,
	?openInstances:Bool,
	?instanceParams:Array<Bool>,
	?specialize:Array<Int>,
	?ambiguous:Bool,
	?owners:Array<String>,
	recvTypeParams:Array<GoType>,
	results:GoAst.FieldList,
	body:GoAst.BlockStmt,
	doc:String,
	source:String,
	recvName:String,
	info:Info,
	declName:String,
	patchRecvName:String,
	patchPack:String,
	pkg:typer.Package.IntermediatePackageType,
}
/**
 * function translated
 * @param decl function declaration 
 * @param data info
 * @param restricted 
 * @param isNamed 
 * @param sel 
 * @param pkg 
 * @param defName 
 * @param disableGenericCasting 
 * @return Array<TypeDefinition>
 * @see https://go.dev/ref/spec#Function_declarations
 */
function typeFunction(decl:GoAst.FuncDecl, data:Info, restricted:Array<String> = null, isNamed:Bool = false, sel:String = "",
		pkg:typer.Package.IntermediatePackageType, defName:String = "", disableGenericCasting:Bool = false):Array<TypeDefinition> {
	final func = typeFunctionAnalyze(decl, data, restricted, isNamed, sel, defName, pkg);
	return typeFunctionEmit(func, disableGenericCasting);
}

function typeFunctionEmit(func:IntermediateFunctionType, disableGenericCasting:Bool):Array<TypeDefinition> {
	final info = func.info;
	var args = getArgs(func, info);
	var meta:Metadata = [];
	final access = [];
	// recv != null
	var recvArg = getRecv(func, info, args, meta);
	if (gen.Patch.funcInline.indexOf(func.patchName) != -1 && access.indexOf(AInline) == -1)
		access.push(AInline);

	var ret = getRet(func, info);
	var block:MacroExpr = getBlock(info, func, args, recvArg);
	if (block == null)
		return null;

	info.restricted = [];

	var doc = func.doc;
	var source = func.source;
	var preamble = "* #go2hx ";
	var index = doc.indexOf(preamble);
	var finalDoc = doc + source;
	if (index != -1) {
		var path = doc.substr(index + preamble.length);
		var params:Array<Expr> = [
			for (arg in args)
				macro $i{arg.name}
		];
		if (args.length > 0 && HaxeAst.isRestType(args[args.length - 1].type))
			params.push(macro...$e{params.pop()});
		var e = macro $i{path}($a{params});
		block = macro return $e;
	}
	if (!disableGenericCasting && (func.typeParams != null || func.recvTypeParams.length > 0)) {
		// block = macro throw "generic function is not supported";
		final genericTypes = getGenericTypes(func, info);
		if (genericTypes.length > 0) {
			final combos = uniqueCombos(getGenericCombos(func, info, genericTypes), info);
			var defs:Array<TypeDefinition> = [];
			// access
			if (combos.length > 1) {
				access.push(AOverload);
				if (access.indexOf(AInline) == -1)
					access.push(AInline);
				access.push(AExtern);
			}
			// go over combination
			final named = func.recvTypeParams.length == 0 && func.specialize != null;
			final names = new Map<String, Bool>();
			final signatures = new Map<String, Bool>();
			var count = 0;
			for (comboList in combos) {
				final implName = named ? func.name
					+ specializationSuffix(func.specialize.map(index -> comboList[index]), info) : func.name + "__tp__" + count;
				count++;
				if (names.exists(implName))
					continue;
				names[implName] = true;
				final funcs = typeGenericFunction(func, finalDoc, comboList, genericTypes, access, info, implName, named);
				// Calls name the specialization, so overloads with the same
				// arguments (type parameter only in the result) are dropped.
				for (f in funcs)
					if (!named || f.name != func.name || !signatures.exists(signature(f)) && (signatures[signature(f)] = true))
						defs.push(f);
			}
			return defs;
		}
	}

	final def:TypeDefinition = {
		name: func.name,
		pos: null,
		pack: [],
		fields: [],
		doc: info.global.noCommentsBool ? "" : finalDoc,
		meta: meta,
		kind: TDField(FFun({
			ret: ret,
			expr: block,
			params: null,
			args: args,
		}), access)
	};

	// local specs
	final specs = info.global.localSpecs[func.declName];
	if (specs != null) {
		for (spec in specs) {
			// trace("add", decl.name.name, spec.name.name);
			final spec = typer.specs.Spec.typeSpec(spec, info, true);
			for (i in 0...info.data.defs.length) {
				if (info.data.defs[i].name == spec.name) {
					info.data.defs[i] = spec;
					break;
				}
			}
		}
		info.global.localSpecs.remove(func.declName);
	}

	return [def];
}

function typeGenericFunction(func:IntermediateFunctionType, finalDoc, comboList:Array<GoType>, genericTypes:Array<GenericType>,
		access:Null<Array<haxe.macro.Expr.Access>>, info:Info, genericName:String, isPublic:Bool):Array<TypeDefinition> {
	info.typeParamMap = [];
	info.typeParamOwners = func.owners ?? [];
	var hasGenericType = false;
	var params:Array<TypeParamDecl> = [];
	// go through the combos and map out what genericTypeName should turn into given GoType
	for (i in 0...comboList.length) {
		final t = comboList[i];
		final name = genericTypeName(t);
		if (name != "") {
			params.push({name: className(name, info)});
		}
		final genericTypeName = genericTypes[i].name;
		info.typeParamMap[genericTypeName] = t;
	}
	for (name => t in info.typeParamMap)
		info.typeParamMap[name] = resolveTypeParams(t, info.typeParamMap);
	final args = getArgs(func, info);
	final meta = [];
	final recvArg = getRecv(func, info, args, meta);
	/*final genericNames = params == null ? [] : [for (i in 0...params.length) params[i].name];
		final identifierNames = genericNames;
		final previousRenameClasses = info.global.renameClasses.copy();
		for (name in identifierNames) {
			info.global.renameClasses[name] = name;
		}
		info.global.renameClasses = previousRenameClasses; */
	final ret = getRet(func, info);
	var block = getBlock(info, func, args, recvArg);
	//final printer = new gen.Printer();
	// Can not add type information to end of function because the function names will be too long
	//final typeStr = args.map(arg -> io.Path.normalizePath(printer.printComplexType(arg.type))).join("_");
	info.typeParamMap = [];
	info.typeParamOwners = [];
	final defs:Array<TypeDefinition> = [];
	var exists = false;
	for (def in defs) {
		if (def.name == genericName) {
			exists = true;
			break;
		}
	}
	if (!exists)
		defs.push({
			name: genericName,
			pos: null,
			pack: [],
			fields: [],
			meta: [],
			kind: TDField(FFun({
				ret: ret,
				params: params,
				args: args,
				expr: block,
			}), isPublic ? access.filter(a -> a != AOverload && a != AInline && a != AExtern && a != APrivate) : noOverloadAccess(access))
		});
	final funcArgs = args.map(arg -> macro $i{arg.name});
	if (funcArgs.length > 0 && typer.HaxeAst.isRestType(args[args.length - 1].type)) {
		funcArgs[funcArgs.length - 1] = macro...$e{funcArgs[funcArgs.length - 1]};
	}
	block = macro $i{genericName}($a{funcArgs});
	if (!typer.HaxeAst.isVoid(ret))
		block = macro return $block;
	defs.push({
		name: func.name,
		pos: null,
		pack: [],
		fields: [],
		doc: info.global.noCommentsBool ? "" : finalDoc,
		meta: meta,
		kind: TDField(FFun({
			ret: ret,
			expr: block,
			params: params,
			args: args,
		}), access)
	});
	return defs;
}

private function noOverloadAccess(access:Array<Access>):Array<Access> {
	final access = access.copy();
	access.remove(AInline);
	access.remove(AOverload);
	access.remove(AExtern);
	if (!access.contains(APrivate))
		access.push(APrivate);
	return access;
}

function getGenericTypes(func:IntermediateFunctionType, info):Array<GenericType> {
	final genericTypes:Array<GenericType> = [];
	if (func.recvTypeParams.length > 0) {
		var index = 0;
		for (param in func.recvTypeParams) {
			final instanceTypes = instanceTypes(func, index++, info);
			switch param {
				case typeParam(name, [constraint]) if (instanceTypes != null):
					if (func.openInstances == true)
						instanceTypes.push(constraint);
					genericTypes.push({name: name, types: instanceTypes});
				case typeParam(name, params):
					makeGenericTypes(name, params, genericTypes);
				default:
					throw "unknown param: " + param;
			}
		}
	}
	if (func.typeParams != null && func.typeParams.list.length > 0) {
		var index = 0;
		for (param in func.typeParams.list) {
			for (name in param.names) {
				final name = name.name;
				final instanceTypes = instanceTypes(func, index++, info);
				final rawType = typeof(param.type, info, false);
				final underlying = getUnderlying(rawType);
				final t = switch rawType {
					case named(_, _, _, _, _.get() => args) if ((args == null || args.length == 0) && underlying.match(interfaceType(false, _))):
						rawType;
					default:
						underlying;
				};
				switch t {
					case typeParam(_, types):
						makeGenericTypes(name, types, genericTypes);
					case _ if (instanceTypes != null):
						if (func.openInstances == true)
							instanceTypes.push(t);
						genericTypes.push({
							name: name,
							types: instanceTypes,
						});
					default:
						genericTypes.push({
							name: name,
							types: [t],
						});
				}
			}
		}
	}
	for (genericType in genericTypes) {
		for (i in 0...genericType.types.length) {
			final constraint = genericType.types[i];
			switch constraint {
				case named("comparable", _, _, _, _):
					genericType.types[i] = named("T__", [], refType({get: () -> invalidType}), true,
						{get: () -> [previouslyNamed(genericType.name), constraint]});
				default:
					if (isAnyInterface(constraint))
						genericType.types[i] = named("T__", [], refType({get: () -> invalidType}), true,
							{get: () -> [previouslyNamed(genericType.name)]});
			}
		}
	}
	return genericTypes;
}

private function instanceTypes(func:IntermediateFunctionType, index:Int, info:Info):Null<Array<GoType>> {
	if (func.instances == null || func.instances.length == 0 || func.instanceParams == null || func.instanceParams[index] != true)
		return null;
	final types:Array<GoType> = [];
	for (args in func.instances) {
		final t = typeof(args[index], info, false);
		if (!Lambda.exists(types, other -> goTypesEqual(other, t, 10)))
			types.push(t);
	}
	return types;
}

function genericTypeName(t:GoType):String {
	return switch t {
		case named("T__", _, _, _, _.get() => [previouslyNamed(path)] | [previouslyNamed(path), _]):
			path;
		default:
			"";
	}
}

function makeGenericTypes(name:String, types:Array<GoType>, genericTypes:Array<GenericType>) {
	final duplicateTypes:Array<GoType> = [];
	types = [for (type in types) replaceNumber(type)];
	for (i in 0...types.length) {
		for (j in 0...types.length) {
			if (duplicateTypes.contains(types[i]) || duplicateTypes.contains(types[j]))
				continue;
			if (i == j)
				continue;
			if (goTypesEqual(types[i], types[j], 10))
				duplicateTypes.push(types[i]);
		}
	}
	for (type in duplicateTypes)
		types.remove(type);
	genericTypes.push({
		name: name,
		types: types,
	});
}

function getGenericCombos(func:IntermediateFunctionType, info, genericTypes:Array<GenericType>) {
	final combos:Array<Array<GoType>> = [];
	function recurse(index:Int, add:Array<GoType>) {
		for (type in genericTypes[index].types) {
			if (index == 0)
				add = [];
			final add = add.copy();
			add.push(type);
			if (index + 1 < genericTypes.length) {
				recurse(index + 1, add);
			} else {
				// trace(add.map(t -> printer.printComplexType(t)));
				combos.push(add);
			}
		}
	}
	if (genericTypes.length > 0)
		recurse(0, []);
	return combos;
}

// Specialized type parameters nested in another one's type, like E in
// S ~[]*E, so a *E to a struct becomes a plain reference.
private function resolveTypeParams(t:GoType, map:Map<String, GoType>):GoType {
	return switch t {
		case typeParam(name, _) if (map.exists(name) && !map[name].match(typeParam(_, _))):
			map[name];
		case pointerType(_.get() => elem):
			final elem = resolveTypeParams(elem, map);
			isRefValue(elem) ? refType({get: () -> elem}) : pointerType({get: () -> elem});
		case sliceType(_.get() => elem):
			final elem = resolveTypeParams(elem, map);
			sliceType({get: () -> elem});
		case arrayType(_.get() => elem, len):
			final elem = resolveTypeParams(elem, map);
			arrayType({get: () -> elem}, len);
		case mapType(_.get() => key, _.get() => value):
			final key = resolveTypeParams(key, map);
			final value = resolveTypeParams(value, map);
			mapType({get: () -> key}, {get: () -> value});
		case chanType(dir, _.get() => elem):
			final elem = resolveTypeParams(elem, map);
			chanType(dir, {get: () -> elem});
		default:
			t;
	}
}

private function signature(def:TypeDefinition):String {
	final printer = new haxe.macro.Printer();
	return switch def.kind {
		case TDField(FFun(f), _): f.args.map(arg -> printer.printComplexType(arg.type)).join(",");
		default: "";
	}
}

// Calls to specializations that overloads can't tell apart use this suffix.
function specializationSuffix(types:Array<GoType>, info:Info):String {
	final printer = new haxe.macro.Printer();
	final key = types.map(t -> printer.printComplexType(toComplexType(haxeIdentity(t), info))).join("_");
	return "__tp__" + ~/[^A-Za-z0-9]+/g.replace(key, "_");
}

// Named non-struct types are emitted as typedefs of their underlying type,
// so combos differing only by such types would yield duplicate overloads.
private function uniqueCombos(combos:Array<Array<GoType>>, info:Info):Array<Array<GoType>> {
	final printer = new haxe.macro.Printer();
	final seen = new Map<String, Bool>();
	return combos.filter(combo -> {
		final key = combo.map(t -> printer.printComplexType(toComplexType(haxeIdentity(t), info))).join(",");
		if (seen.exists(key))
			return false;
		seen[key] = true;
		return true;
	});
}

private function haxeIdentity(t:GoType):GoType {
	return switch t {
		case named(_, _, underlying, _, _.get() => params) if ((params == null || params.length == 0)
			&& !getUnderlying(underlying).match(structType(_) | interfaceType(_, _) | invalidType)):
			haxeIdentity(underlying);
		case sliceType(_.get() => elem):
			final elem = haxeIdentity(elem);
			sliceType({get: () -> elem});
		case pointerType(_.get() => elem):
			final elem = haxeIdentity(elem);
			pointerType({get: () -> elem});
		case refType(_.get() => elem):
			final elem = haxeIdentity(elem);
			refType({get: () -> elem});
		case arrayType(_.get() => elem, len):
			final elem = haxeIdentity(elem);
			arrayType({get: () -> elem}, len);
		case mapType(_.get() => key, _.get() => value):
			final key = haxeIdentity(key);
			final value = haxeIdentity(value);
			mapType({get: () -> key}, {get: () -> value});
		default:
			t;
	}
}

function typeFunctionAnalyze(decl:GoAst.FuncDecl, data:Info, restricted:Array<String>, isNamed:Bool, sel:String, recvName:String,
		pkg:typer.Package.IntermediatePackageType):IntermediateFunctionType {
	final info = new Info();
	info.blankCounter = data.blankCounter;
	info.data = data.data;
	info.reflectTypesData = data.reflectTypesData;
	info.renameClasses = [];
	info.classNames = data.classNames.copy();
	info.renameIdents = data.renameIdents.copy();
	info.localIdents = data.localIdents.copy();
	// global set
	info.global = data.global;
	// global vars reset
	info.global.deferBool = false;
	info.locals = data.locals;
	info.localUnderlyingNames = data.localUnderlyingNames.copy();
	final name = formatHaxeFieldName(decl.name.name, info);
	final irFunc:IntermediateFunctionType = {
		name: name,
		doc: gen.Doc.getDocComment(decl),
		source: gen.Doc.getSource(decl, info),
		params: decl.type.params,
		patchName: recvName != "" ? '${info.global.module.path}.$recvName:$name' : info.global.module.path + ":" + name,
		patchRecvName: recvName,
		patchPack: info.global.module.path,
		varType: null,
		varName: "",
		varCT: null,
		returnNames: [],
		returnNamed: false,
		returnTypes: null,
		typeParams: decl.type.typeParams,
		instances: decl.instances,
		openInstances: decl.openInstances,
		instanceParams: decl.instanceParams,
		specialize: decl.specialize,
		ambiguous: decl.ambiguous,
		owners: decl.owners,
		recvTypeParams: [],
		results: decl.type.results,
		body: decl.body,
		recvName: "",
		info: info,
		declName: decl.name.name,
		pkg: pkg,
	};

	if (decl.recv != null) {
		var varName = decl.recv.list[0].names.length > 0 ? decl.recv.list[0].names[0].name : "";
		var varType = typeof(decl.recv.list[0].type, info, false);
		if (isPointer(varType) || isRef(varType)) {
			switch getElem(varType) {
				case named(_, _, _, _, _.get() => params):
					irFunc.recvTypeParams = params;
				default:
			}
		} else {
			switch varType {
				case named(_, _, _, _, _.get() => params):
					irFunc.recvTypeParams = params;
				default:
			}
		}
		if (varName != "") {
			varName = typer.exprs.Ident.nameIdent(varName, false, true, info);
		} else {
			varName = "_";
		}
		irFunc.recvName = getRecvName(decl.recv.list[0].type, info);
		irFunc.varName = varName;
		irFunc.varType = varType;
		irFunc.varCT = varType -> {
			final ct = toComplexType(varType, info);
			switch ct {
				case TPath(p):
					var f = null;
					f = (p:TypePath) -> {
						if (p.pack.length == 1 && p.pack[0] == "go" && (p.name == "Pointer" || p.name == "Ref")) {
							switch p.params[0] {
								case TPType(TPath(p)):
									return f(p);
								default:
							}
						}
						return p;
					}
					p = f(p);
				default:
			}
			return ct;
		};
	}
	info.funcName = irFunc.name;
	info.restricted = restricted;
	return irFunc;
}

function typeFieldListReturn(fieldList:GoAst.FieldList, info:Info, retValuesBool:Bool):ComplexType { // A single type or Anonymous struct type
	// reset
	var returnComplexTypes:Array<ComplexType> = [];
	var returnNamed:Bool = false;
	var returnNames:Array<String> = [];
	var returnTypes:Array<GoType> = [];
	if (fieldList == null) {
		final t = TPath({
			name: "Void",
			pack: [],
		});
		if (retValuesBool) {
			info.returnNamed = returnNamed;
			info.returnNames = returnNames;
			info.returnTypes = returnTypes;
			info.returnType = t;
			info.returnComplexTypes = returnComplexTypes;
		}
		return t;
	}

	for (group in fieldList.list) {
		final ct = typeExprType(group.type, info);
		var t = typeof(group.type, info, false);
		// trace(printer.printComplexType(ct), group.type.id);
		if (group.names.length == 0) {
			returnTypes.push(t);
			returnNames.push("_" + returnNames.length);
			returnComplexTypes.push(ct);
			continue;
		} else {
			returnNamed = true;
		}
		for (name in group.names) {
			if (name.name == "_") {
				returnNames.push("_" + returnNames.length);
			} else {
				returnNames.push(typer.exprs.Ident.nameIdent(name.name, false, true, info));
			}
			returnTypes.push(t);
			returnComplexTypes.push(ct);
		}
	}

	var type = if (returnComplexTypes.length > 1) {
		TAnonymous([
			for (i in 0...returnComplexTypes.length)
				{
					name: "_" + i,
					pos: null,
					kind: FVar(returnComplexTypes[i])
				}
		]);
	} else {
		if (returnComplexTypes.length == 0) {
			TPath({
				name: "Void",
				pack: [],
			});
		} else {
			returnComplexTypes[0];
		}
	}

	if (retValuesBool) {
		info.returnNamed = returnNamed;
		info.returnNames = returnNames;
		info.returnTypes = returnTypes;
		info.returnType = type;
		info.returnComplexTypes = returnComplexTypes;
	}
	return type;
}

function typeFieldListArgs(list:GoAst.FieldList, info:Info):Array<FunctionArg> { // Array of FunctionArgs
	var args:Array<FunctionArg> = [];
	var counter = 0;
	if (list == null)
		return [];
	for (field in list.list) {
		var type = typeExprType(field.type, info); // null can be assumed as interface{}
		if (field.names.length == 0) {
			args.push({
				name: "_" + counter++,
				type: type,
			});
			continue;
		}
		for (name in field.names) {
			final argName = typer.exprs.Ident.nameIdent(name.name, false, true, info);
			args.push({
				name: argName,
				type: type,
			});
		}
	}
	return args;
}

function argsTranslate(args:Array<FunctionArg>, block:Expr, argsFields:GoAst.FieldList, info:Info, recvArg:RecvArg, hasPatch:Bool):MacroExpr {
	switch block.expr {
		case EBlock(exprs):
			if (recvArg != null && !isPointer(recvArg.vt) && !hasPatch) {
				final name = recvArg.name;
				info.localIdents.push(name);
				var expr = HaxeAst.passByCopy(recvArg.vt, macro $i{name}, info);
				final ct = recvArg.type;
				if (isRef(recvArg.vt)) {
					final t = recvArg.vt;
					final ct = toComplexType(t, info);
					final gt = toReflectType(t, info, [], false);
					expr = typer.exprs.Expr.setRef(expr, t, info);
				}
				exprs.unshift(macro @:recv var $name:$ct = $expr);
				
			}
			if (!hasPatch) {
				for (arg in args) {
					switch arg.type {
						case TPath(p):
							if (p.name == "Rest" && p.pack.length == 1 && p.pack[0] == "haxe" && p.params != null && p.params.length == 1) {
								final name = arg.name;
								switch p.params[0] {
									case TPType(ct):
										// new go.Slice<$ct>($i{name}.length, 0, ...$i{name}));
										exprs.unshift(macro var $name = new go.Slice<$ct>($i{name}.length, 0, ...$i{name}));
									// exprs.unshift(macro var $name:go.Slice<$ct> = $i{name}.toArray());
									default:
								}
							}
						default:
					}
				}
			}
			block.expr = EBlock(exprs);
		default:
	}
	return block;
}

function funcReset(info:Info) {
	info.global.deferBool = false;
}

function getRecvName(recv:GoAst.Expr, info:Info):String {
	if (recv.id == "StarExpr" || recv.id == "IndexExpr" || recv.id == "IndexListExpr") {
		return getRecvName(recv.x, info);
	}
	if (recv.id == "Ident") {
		final declaredType = hashTypeToExprType(recv.type, info);
		if (declaredType != null && declaredType.id == "Named")
			return recvClassName(declaredType.path, info);
	}
	final t = typeof(recv, info, false);
	switch t {
		case named(path, _, _, _, _):
			return recvClassName(path, info);
		default:
			throw info.panic() + "invalid recv type: " + t;
	}
}

private function recvClassName(path:String, info:Info):String {
	final index = path.indexOf("[");
	if (index != -1)
		path = path.substr(0, index);
	return className(Path.extension(Path.withoutDirectory(path)), info);
}

private inline function getArgs(func, info):Array<FunctionArg> {
	return typeFieldListArgs(func.params, info);
}

private inline function getRecv(func:IntermediateFunctionType, info, args:Array<FunctionArg>, meta:Metadata):RecvArg {
	if (func.varType != null) {
		meta.push({name: ":keep", pos: null});
		// trace(func.name, isPointer(func.varType), func.varType);
		if (isPointer(func.varType)) {
			meta.push({name: ":pointer", pos: null});
		}
		final recvArg:RecvArg = {
			name: func.varName,
			type: func.varCT(func.varType),
			vt: func.varType,
			meta: isPointer(func.varType) ? [{name: ":pointer", pos: null}] : []
		};
		args.unshift(cast recvArg);
		return recvArg;
	}
	return null;
}

typedef RecvArg = {
	name:String,
	type:ComplexType,
	vt:GoType,
	meta:Metadata,
}

private inline function getRet(func:IntermediateFunctionType, info) {
	return typeFieldListReturn(func.results, info, true);
}

private function getBlock(info, func:IntermediateFunctionType, args, recvArg:RecvArg) {
	var patch:MacroExpr = null;
	#if !macro
	patch = gen.Patch2.getFunction(func.patchPack, func.name, func.patchRecvName, func.pkg);
	#end
	var block:MacroExpr = if (patch != null) {
		patch;
	} else if (info.global.externBool && !StringTools.endsWith(info.global.module.path, "_test")) {
		info.returnNamed = false;
		macro throw ${HaxeAst.makeString(func.recvName + ":" + info.global.path + "." + func.name + " is not yet implemented")};
	} else {
		var block = typer.stmts.Block.typeBlockStmt(func.body, info, true);
		if (func.name == "_init" && func.varType == null) {
			switch block.expr {
				case EBlock(exprs):
					info.global.initBlock = info.global.initBlock.concat(exprs);
				default:
			}
			return null;
		}
		final cond = gen.Patch.skipTests[func.patchName];
		if (cond != null) {
			block = getSkipTestBlock(cond, block, func, info);
		}
		unreachableEnd(func, block);
		macro $block;
	}

	return argsTranslate(args, block, func.params, info, recvArg, patch != null);
}

// Go accepts a switch, select or loop where every path returns as the final
// statement; Haxe's flow analysis can't see through the lowered form.
private function unreachableEnd(func:IntermediateFunctionType, block:Expr) {
	if (func.results == null || func.results.list.length == 0 || func.body?.list == null)
		return;
	final last = func.body.list[func.body.list.length - 1];
	if (last == null || !["SwitchStmt", "TypeSwitchStmt", "SelectStmt", "ForStmt", "LabeledStmt"].contains(last.id))
		return;
	switch block.expr {
		case EBlock(exprs):
			switch exprs[exprs.length - 1]?.expr {
				case EReturn(_), EThrow(_):
				default:
					exprs.push(macro throw "unreachable");
			}
		default:
	}
}

function hasPatchFunction(func):Bool {
	#if !macro
	return gen.Patch2.hasFunction(func.patchPack, func.name, func.patchRecvName, func.pkg);
	#else
	return false;
	#end
}

function getSkipTestBlock(cond, block, func:IntermediateFunctionType, info) {
	switch block.expr {
		case EBlock(exprs):
			final deferBool = info.global.deferBool;
			info.global.deferBool = false;
			final e = typer.stmts.Return.typeReturnStmt({results: [], returnPos: 0}, info);
			info.global.deferBool = deferBool;
			if (cond.length == 0) {
				return macro {
					go.Go.println('-- SKIP: ' + $e{makeExpr(func.name)});
					$e;
				};
			} else {
				final targets = HaxeAst.makeString("(" + cond.join(" || ") + ")");
				return macro @:define($targets) {
					go.Go.println('-- SKIP: ' + $e{makeExpr(func.name)});
					go.Go.println(" skip targets: " + $e{HaxeAst.makeString(cond.join(", "))});
					$e;
				};
			}
		default:
			throw "not a block expr";
	}
}

@:structInit
private class GenericType {
	public var name:String = "";
	public var types:Array<GoType> = [];

	public function new(name, types) {
		this.name = name;
		this.types = types;
	}
}
