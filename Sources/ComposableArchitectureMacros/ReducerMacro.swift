import Foundation
import SwiftDiagnostics
import SwiftOperators
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

#if !canImport(SwiftSyntax600)
  import SwiftSyntaxMacroExpansion
#endif

public enum ReducerMacro {
}

extension ReducerMacro: ExtensionMacro {
  public static func expansion<D: DeclGroupSyntax, T: TypeSyntaxProtocol, C: MacroExpansionContext>(
    of node: AttributeSyntax,
    attachedTo declaration: D,
    providingExtensionsOf type: T,
    conformingTo protocols: [TypeSyntax],
    in context: C
  ) throws -> [ExtensionDeclSyntax] {
    if let inheritanceClause = declaration.inheritanceClause,
      inheritanceClause.inheritedTypes.contains(
        where: {
          ["Reducer"].withQualified.contains($0.type.trimmedDescription)
        }
      )
    {
      return []
    }
    let proto =
      declaration.isEnum
      ? "ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer"
      : "ComposableArchitecture.Reducer"
    let ext: DeclSyntax =
      """
      \(declaration.attributes.availability)extension \(type.trimmed): \(raw: proto) {}
      """
    return [ext.cast(ExtensionDeclSyntax.self)]
  }
}

extension ReducerMacro: MemberAttributeMacro {
  public static func expansion<D: DeclGroupSyntax, M: DeclSyntaxProtocol, C: MacroExpansionContext>(
    of node: AttributeSyntax,
    attachedTo declaration: D,
    providingAttributesFor member: M,
    in context: C
  ) throws -> [AttributeSyntax] {
    if let enumDecl = member.as(EnumDeclSyntax.self) {
      var attributes: [String] = []
      switch enumDecl.name.text {
      case "State":
        attributes = ["CasePathable", "dynamicMemberLookup"]
      case "Action":
        attributes = ["CasePathable"]
      default:
        break
      }
      if let inheritanceClause = enumDecl.inheritanceClause,
        inheritanceClause.inheritedTypes.contains(
          where: {
            ["CasePathable"].withCasePathsQualified.contains($0.type.trimmedDescription)
          }
        )
      {
        attributes.removeAll(where: { $0 == "CasePathable" })
      }
      for attribute in enumDecl.attributes {
        guard
          case .attribute(let attribute) = attribute,
          let attributeName = attribute.attributeName.as(IdentifierTypeSyntax.self)?.name.text
        else { continue }
        attributes.removeAll(where: { $0 == attributeName })
      }
      return attributes.map {
        AttributeSyntax(attributeName: IdentifierTypeSyntax(name: .identifier($0)))
      }
    } else if let property = member.as(VariableDeclSyntax.self),
      property.bindingSpecifier.text == "var",
      property.bindings.count == 1,
      let binding = property.bindings.first,
      let identifier = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier,
      identifier.text == "body",
      case .getter = binding.accessorBlock?.accessors,
      let genericArguments = binding.typeAnnotation?
        .type.as(SomeOrAnyTypeSyntax.self)?
        .constraint.as(IdentifierTypeSyntax.self)?
        .genericArgumentClause?
        .arguments
    {
      for attribute in property.attributes {
        guard
          case .attribute(let attribute) = attribute,
          let attributeName = attribute.attributeName.as(IdentifierTypeSyntax.self)?.name.text
        else { continue }
        guard
          !attributeName.starts(with: "ReducerBuilder"),
          !attributeName.starts(with: "ComposableArchitecture.ReducerBuilder")
        else { return [] }
      }
      let genericArguments =
        genericArguments.count == 1
        ? "\(genericArguments.description).State, \(genericArguments.description).Action"
        : "\(genericArguments)"
      return [
        AttributeSyntax(
          attributeName: IdentifierTypeSyntax(
            name: .identifier("ComposableArchitecture.ReducerBuilder<\(genericArguments)>")
          )
        )
      ]
    } else if let enumCaseDecl = member.as(EnumCaseDeclSyntax.self),
      enumCaseDecl.elements.count == 1,
      let element = enumCaseDecl.elements.first
    {
      if let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first
      {
        if parameter.type.as(IdentifierTypeSyntax.self)?.isEphemeral == true {
          return [
            AttributeSyntax(
              attributeName: IdentifierTypeSyntax(
                name: .identifier("ReducerCaseEphemeral")
              )
            )
          ]
        } else {
          return []
        }
      } else {
        return [
          AttributeSyntax(
            attributeName: IdentifierTypeSyntax(
              name: .identifier("ReducerCaseIgnored")
            )
          )
        ]
      }
    } else {
      return []
    }
  }
}

extension IdentifierTypeSyntax {
  fileprivate var isEphemeral: Bool {
    self.name.text == "AlertState" || self.name.text == "ConfirmationDialogState"
  }
}

extension ReducerMacro: MemberMacro {
  public static func expansion(
    of node: AttributeSyntax,
    providingMembersOf declaration: some DeclGroupSyntax,
    conformingTo protocols: [TypeSyntax],
    in context: some MacroExpansionContext
  ) throws -> [DeclSyntax] {
    try _expansion(of: node, providingMembersOf: declaration, conformingTo: protocols, in: context)
  }

  public static func expansion<D: DeclGroupSyntax, C: MacroExpansionContext>(
    of node: AttributeSyntax,
    providingMembersOf declaration: D,
    in context: C
  ) throws -> [DeclSyntax] {
    try _expansion(of: node, providingMembersOf: declaration, conformingTo: [], in: context)
  }

  private static func _expansion(
    of node: AttributeSyntax,
    providingMembersOf declaration: some DeclGroupSyntax,
    conformingTo protocols: [TypeSyntax],
    in context: some MacroExpansionContext
  ) throws -> [DeclSyntax] {
    let explicitAccess = declaration.modifiers.first {
      [
        .keyword(.public),
        .keyword(.package),
        .keyword(.internal),
        .keyword(.fileprivate),
        .keyword(.private),
      ].contains($0.name.tokenKind)
    }
    let access: DeclModifierSyntax?
    if let explicitAccess {
      access =
        [.keyword(.public), .keyword(.package)].contains(explicitAccess.name.tokenKind)
        ? explicitAccess
        : nil
    } else {
      #if canImport(SwiftSyntax510)
        // Skip the attached declaration itself if the compiler includes it in `lexicalContext`.
        var lexicalContext = context.lexicalContext[...]
        if let first = lexicalContext.first,
          let named = declaration.asProtocol((any NamedDeclSyntax).self),
          let contextNamed = first.asProtocol((any NamedDeclSyntax).self),
          first.kind == declaration.kind,
          contextNamed.name.text == named.name.text
        {
          lexicalContext = lexicalContext.dropFirst()
        }
        access = lexicalContext.first?
          .as(ExtensionDeclSyntax.self)?
          .modifiers.first {
            [.keyword(.public), .keyword(.package)].contains($0.name.tokenKind)
          }?
          .trimmed.with(\.trailingTrivia, .space)
      #else
        access = nil
      #endif
    }
    let typeNames = declaration.memberBlock.members.compactMap {
      $0.decl.as(StructDeclSyntax.self)?.name.text
        ?? $0.decl.as(TypeAliasDeclSyntax.self)?.name.text
        ?? $0.decl.as(EnumDeclSyntax.self)?.name.text
    }
    let hasState = typeNames.contains("State")
    let hasAction = typeNames.contains("Action")
    let bindings = declaration.memberBlock.members.flatMap {
      $0.decl.as(VariableDeclSyntax.self)?.bindings ?? []
    }
    let hasReduceMethod = declaration.memberBlock.members.contains {
      guard
        let method = $0.decl.as(FunctionDeclSyntax.self),
        method.name.text == "reduce",
        method.signature.parameterClause.parameters.count == 2,
        let state = method.signature.parameterClause.parameters.first,
        state.firstName.text == "into",
        state.type.as(AttributedTypeSyntax.self)?.isInout == true,
        method.signature.parameterClause.parameters.last?.firstName.text == "action",
        method.signature.effectSpecifiers == nil,
        method.signature.returnClause?.type.as(IdentifierTypeSyntax.self) != nil
      else {
        return false
      }
      let body = method.body?.statements.map(\.trimmedDescription).joined(separator: "\n") ?? ""
      context.diagnose(
        Diagnostic(
          node: method.name,
          message: MacroExpansionWarningMessage(
            """
            'reduce(into:action:)' is deprecated: Reducers should be defined using the 'body' \
            property and a 'Reduce'.
            """
          ),
          fixIt: .replace(
            message: MacroExpansionFixItMessage(
              """
              Use 'body' instead
              """
            ),
            oldNode: method,
            newNode: DeclSyntax(
              """
              var body: some Reducer<State, Action> {
              Reduce { state, action in
              \(raw: body)
              }
              }
              """
            )
            .with(\.leadingTrivia, method.leadingTrivia)
          )
        )
      )
      return true
    }
    let hasExplicitReducerBody =
      bindings.contains {
        guard $0.initializer == nil
        else { return true }
        guard
          let name = $0.typeAnnotation?.type.as(SomeOrAnyTypeSyntax.self)?.constraint
            .as(IdentifierTypeSyntax.self)?.name.text
        else {
          return false
        }
        return ["Reducer", "ReducerOf"].withQualified.contains(name)
      } || hasReduceMethod
    let hasBody =
      bindings.contains {
        $0.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "body"
      } || hasReduceMethod
    var decls: [DeclSyntax] = []
    if let enumDecl = declaration.as(EnumDeclSyntax.self) {
      var enumCaseElements = [ReducerCase](members: enumDecl.memberBlock.members)
      if hasAction {
        let actionEnum = enumDecl.memberBlock.members.lazy
          .compactMap { $0.decl.as(EnumDeclSyntax.self) }
          .first { $0.name.text == "Action" }
        if let actionEnum {
          enumCaseElements = enumCaseElements.resolvingExplicitActions(
            [ReducerCase](members: actionEnum.memberBlock.members)
          )
        }
      }
      var stateCaseDecls: [String] = []
      var actionCaseDecls: [String] = []
      var reducerIfCaseLets: [String] = []
      var storeCases: [String] = []
      var storeScopes: [String] = []
      var storeCasePathProperties: [String] = []
      var storeCaseKeyPathReflections: [String] = []
      var storeCaseKeyPathAppends: [String] = []

      for enumCaseElement in enumCaseElements {
        stateCaseDecls.append(enumCaseElement.stateCaseDecl)
        actionCaseDecls.append(enumCaseElement.actionCaseDecl)
        if let reducerIfCaseLet = enumCaseElement.reducerIfCaseLet {
          reducerIfCaseLets.append(reducerIfCaseLet)
        }
        storeCases.append(enumCaseElement.storeCase)
        storeScopes.append(enumCaseElement.storeScope)
        storeCasePathProperties.append(enumCaseElement.storeCasePathProperty(access: access))
        storeCaseKeyPathReflections.append(
          enumCaseElement.storeCaseKeyPathStatement {
            """
            if case .\($0) = self {
            return \\.\($0)
            }
            """
          }
        )
        storeCaseKeyPathAppends.append(
          enumCaseElement.storeCaseKeyPathStatement { "allCaseKeyPaths.append(\\.\($0))" }
        )
      }
      storeCaseKeyPathReflections.removeAll(where: \.isEmpty)
      storeCaseKeyPathAppends.removeAll(where: \.isEmpty)
      if !hasState {
        var conformances: [String] = []
        if case .argumentList(let arguments) = node.arguments,
          let startIndex = arguments.firstIndex(where: { $0.label?.text == "state" })
        {
          let endIndex =
            arguments.firstIndex(where: { $0.label?.text == "action" })
            ?? arguments.endIndex
          conformances.append(
            contentsOf: arguments[startIndex..<endIndex].compactMap {
              $0.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text.capitalized
            }
          )
        }
        decls.append(
          """
          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          \(access)enum State: ComposableArchitecture.CaseReducerState\
          \(raw: conformances.isEmpty ? "" : ", \(conformances.joined(separator: ", "))") {
          \(access)typealias StateReducer = \(enumDecl.name.trimmed)
          \(raw: stateCaseDecls.map(\.description).joined(separator: "\n"))
          }
          """
        )
      }
      if !hasAction {
        var conformances: [String] = []
        if case .argumentList(let arguments) = node.arguments,
          let startIndex = arguments.firstIndex(where: { $0.label?.text == "action" })
        {
          conformances.append(
            contentsOf: arguments[startIndex..<arguments.endIndex].compactMap {
              $0.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text.capitalized
            }
          )
        }
        decls.append(
          """
          @CasePathable
          \(access)enum Action\
          \(raw: conformances.isEmpty ? "" : ": \(conformances.joined(separator: ", "))") {
          \(raw: actionCaseDecls.map(\.description).joined(separator: "\n"))
          }
          """
        )
      }
      if !hasBody {
        let staticVarBody =
          reducerIfCaseLets.isEmpty
          ? "ComposableArchitecture.EmptyReducer<Self.State, Self.Action>"
          : "Reduce<Self.State, Self.Action>"

        var body = ""
        if reducerIfCaseLets.isEmpty {
          body.append(
            """
            ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            """
          )
        } else {
          body = """
            ComposableArchitecture.Reduce(
            ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            \(reducerIfCaseLets.joined(separator: "\n"))
            )
            """
        }
        decls.append(
          """
          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          \(access)static var body: \(raw: staticVarBody) {
          \(raw: body)
          }
          """
        )
      }
      if !typeNames.contains("CaseScope") {
        let caseBody = (storeCaseKeyPathReflections + ["return \\.never"]).joined(separator: "\n")
        let allCaseKeyPathsBody =
          storeCaseKeyPathAppends.isEmpty
          ? "[]"
          : """
          var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
          \(storeCaseKeyPathAppends.joined(separator: "\n"))
          return allCaseKeyPaths
          """
        var caseKeyPathsDeprecation = ""
        #if ComposableArchitecture2Deprecations
          if enumCaseElements.contains(where: \.hasDeprecatedCasePath) {
            caseKeyPathsDeprecation = """
              @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' \
              and declare their actions in an explicit 'Action' enum")

              """
          }
        #endif
        decls.append(
          """
          @dynamicMemberLookup
          \(access)enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
          \(raw: storeCases.joined(separator: "\n"))
          \(access)struct AllCasePaths {
          \(raw: storeCasePathProperties.joined(separator: "\n"))
          }
          \(access)static var allCasePaths: AllCasePaths { AllCasePaths() }
          \(raw: caseKeyPathsDeprecation)\(access)var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
          \(raw: caseBody)
          }
          \(raw: caseKeyPathsDeprecation)\(access)static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
          \(raw: allCaseKeyPathsBody)
          }
          }
          """
        )
      }
      if !declaration.memberBlock.members.contains(
        where: { $0.decl.as(FunctionDeclSyntax.self)?.name.text == "scope" }
      ) {
        decls.append(
          """
          @preconcurrency @MainActor
          \(access)static func scope(\
          _ store: ComposableArchitecture.Store<Self.State, Self.Action>\
          ) -> CaseScope {
          switch store.state {
          \(raw: storeScopes.joined(separator: "\n"))
          }
          }
          """
        )
      }
      return decls
    } else {
      if let arguments = node.arguments {
        context.diagnose(
          Diagnostic(
            node: arguments,
            message: MacroExpansionErrorMessage(
              "Argument passed to call that takes no arguments when applied to a struct"
            ),
            fixIt: .replace(
              message: MacroExpansionFixItMessage("Remove '(\(arguments))'"),
              oldNode: node,
              newNode:
                node
                .with(\.leftParen, nil)
                .with(\.arguments, nil)
                .with(\.rightParen, nil)
            )
          )
        )
      }
      if !hasState && !hasExplicitReducerBody {
        decls.append(
          """
          @ObservableState
          \(access)struct State: Codable, Equatable, Hashable, Sendable {
          \(access)init() {}
          }
          """
        )
      }
      if !hasAction && !hasExplicitReducerBody {
        decls.append("\(access)enum Action: Equatable, Hashable, Sendable {}")
      }
      if !hasBody {
        decls.append("\(access)let body = ComposableArchitecture.EmptyReducer<State, Action>()")
      }
      return decls
    }
  }
}

private enum ReducerCase {
  case element(
    EnumCaseElementSyntax, attribute: Attribute? = nil, explicitActionType: TypeSyntax? = nil)
  indirect case ifConfig([IfConfig])

  enum Attribute {
    case ephemeral
    case ignored
  }

  struct IfConfig {
    let poundKeyword: TokenSyntax
    let condition: ExprSyntax?
    let cases: [ReducerCase]
  }

  private static var ephemeralCasePathDeprecation: String {
    #if ComposableArchitecture2Deprecations
      return """
        @available(*, deprecated, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
        """
    #else
      return ["iOS", "macOS", "tvOS", "watchOS"]
        .map {
          """
          @available(\($0), deprecated: 9999, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
          """
        }
        .joined(separator: "\n")
    #endif
  }

  private static func renderedIfConfig(
    _ configs: [IfConfig],
    transform: (ReducerCase) -> String?
  ) -> String? {
    var clauses: [String] = []
    var prunedConditions: [String] = []
    for config in configs {
      let cases = config.cases.compactMap(transform).filter {
        !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      }
      var poundKeyword = config.poundKeyword.text
      var condition = config.condition?.trimmedDescription
      guard !cases.isEmpty else {
        if let condition { prunedConditions.append("!(\(condition))") }
        continue
      }
      if !prunedConditions.isEmpty {
        poundKeyword = clauses.isEmpty ? "#if" : "#elseif"
        condition = (prunedConditions + (condition.map { ["(\($0))"] } ?? []))
          .joined(separator: " && ")
      }
      clauses.append(
        """
        \(poundKeyword) \(condition ?? "")
        \(cases.joined(separator: "\n"))
        """
      )
    }
    guard !clauses.isEmpty else { return nil }
    return clauses.joined(separator: "\n") + "#endif\n"
  }

  var stateCaseDecl: String {
    switch self {
    case .element(let element, let attribute, _):
      if attribute != .ignored,
        let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first,
        parameter.type.is(IdentifierTypeSyntax.self) || parameter.type.is(MemberTypeSyntax.self)
      {
        let stateCase = attribute == .ephemeral ? element : element.suffixed("State").type
        return "case \(stateCase.trimmedDescription)"
      } else {
        return "case \(element.trimmedDescription)"
      }

    case .ifConfig(let configs):
      return Self.renderedIfConfig(configs) { $0.stateCaseDecl } ?? ""
    }
  }

  var actionCaseDecl: String {
    switch self {
    case .element(let element, let attribute, _):
      if attribute != .ignored,
        let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first,
        parameter.type.is(IdentifierTypeSyntax.self) || parameter.type.is(MemberTypeSyntax.self)
      {
        if let type = parameter.type.as(IdentifierTypeSyntax.self),
          type.isEphemeral,
          let generics = type.genericArgumentClause?.arguments,
          generics.count == 1,
          let generic = generics.first?.argument.trimmedDescription
        {
          return "case \(element.name)(\(generic))"
        } else {
          return "case \(element.suffixed("Action").type.trimmedDescription)"
        }
      } else {
        return "case \(element.name)(Swift.Never)"
      }

    case .ifConfig(let configs):
      return Self.renderedIfConfig(configs) { $0.actionCaseDecl } ?? ""
    }
  }

  var reducerIfCaseLet: String? {
    switch self {
    case .element(let element, let attribute, _):
      if attribute == nil,
        let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first,
        parameter.type.is(IdentifierTypeSyntax.self) || parameter.type.is(MemberTypeSyntax.self)
      {
        let name = element.name.text
        let type = parameter.type
        let reducer = parameter.defaultValue?.value.trimmedDescription ?? "\(type.trimmed)()"
        return """
          .ifCaseLet(\\Self.State.Cases.\(name), action: \\Self.Action.Cases.\(name)) {
            \(reducer)
          }
          """
      } else {
        return nil
      }
    case .ifConfig(let configs):
      return Self.renderedIfConfig(configs) { $0.reducerIfCaseLet }
    }
  }

  func storeCasePathProperty(access: DeclModifierSyntax?) -> String {
    let accessPrefix = access?.name.text.appending(" ") ?? ""
    switch self {
    case .element(let element, let attribute, let explicitActionType):
      let name = element.name.text
      if attribute == nil,
        let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first,
        parameter.type.is(IdentifierTypeSyntax.self) || parameter.type.is(MemberTypeSyntax.self)
      {
        let type = parameter.type
        return """
          \(accessPrefix)var \(name): CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<\(type.trimmed)>> {
          CasePaths.AnyCasePath(
          embed: CaseScope.\(name),
          extract: { guard case let .\(name)(v0) = $0 else { return nil }; return v0 }
          )
          }
          """
      } else if let explicitActionType,
        let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first
      {
        let stateType = parameter.type
        return """
          \(accessPrefix)var \(name): CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.Store<\(stateType.trimmed), \(explicitActionType.trimmed)>> {
          CasePaths.AnyCasePath(
          embed: CaseScope.\(name),
          extract: { guard case let .\(name)(v0) = $0 else { return nil }; return v0 }
          )
          }
          """
      } else if let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first
      {
        return """
          \(attribute == .ephemeral ? Self.ephemeralCasePathDeprecation + "\n" : "")\(accessPrefix)var \(name): CasePaths.AnyCasePath<CaseScope, \(parameter.type.trimmed)> {
          CasePaths.AnyCasePath(
          embed: CaseScope.\(name),
          extract: { guard case let .\(name)(v0) = $0 else { return nil }; return v0 }
          )
          }
          """
      } else if element.parameterClause?.parameters != nil {
        return ""
      } else {
        return """
          \(accessPrefix)var \(name): CasePaths.AnyCasePath<CaseScope, Void> {
          CasePaths.AnyCasePath(
          embed: { CaseScope.\(name) },
          extract: { guard case .\(name) = $0 else { return nil }; return () }
          )
          }
          """
      }
    case .ifConfig(let configs):
      return Self.renderedIfConfig(configs) { $0.storeCasePathProperty(access: access) } ?? ""
    }
  }

  var hasDeprecatedCasePath: Bool {
    switch self {
    case .element(_, let attribute, let explicitActionType):
      return attribute == .ephemeral && explicitActionType == nil
    case .ifConfig(let configs):
      return configs.contains { $0.cases.contains(where: \.hasDeprecatedCasePath) }
    }
  }

  func storeCaseKeyPathStatement(_ statement: (_ name: String) -> String) -> String {
    switch self {
    case .element(let element, _, _):
      guard element.parameterClause.map({ $0.parameters.count == 1 }) ?? true else { return "" }
      return statement(element.name.text)
    case .ifConfig(let configs):
      return Self.renderedIfConfig(configs) { $0.storeCaseKeyPathStatement(statement) } ?? ""
    }
  }

  var storeCase: String {
    switch self {
    case .element(let element, let attribute, let explicitActionType):
      if attribute == nil,
        let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first,
        parameter.type.is(IdentifierTypeSyntax.self) || parameter.type.is(MemberTypeSyntax.self)
      {
        let name = element.name.text
        let type = parameter.type
        return "case \(name)(ComposableArchitecture.StoreOf<\(type.trimmed)>)"
      } else if let explicitActionType,
        let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first
      {
        let name = element.name.text
        let stateType = parameter.type
        return
          "case \(name)(ComposableArchitecture.Store<\(stateType.trimmed), \(explicitActionType.trimmed)>)"
      } else {
        return "case \(element.trimmedDescription)"
      }
    case .ifConfig(let configs):
      return Self.renderedIfConfig(configs) { $0.storeCase } ?? ""
    }
  }

  var storeScope: String {
    switch self {
    case .element(let element, let attribute, let explicitActionType):
      let name = element.name.text
      if attribute == nil,
        let parameterClause = element.parameterClause,
        parameterClause.parameters.count == 1,
        let parameter = parameterClause.parameters.first,
        parameter.type.is(IdentifierTypeSyntax.self) || parameter.type.is(MemberTypeSyntax.self)
      {
        return """
          case .\(name):
          return .\(name)(store._scope(\\.\(name), action: \\.\(name))!)
          """
      } else if explicitActionType != nil {
        return """
          case .\(name):
          return .\(name)(store._scope(\\.\(name), action: \\.\(name))!)
          """
      } else if let parameters = element.parameterClause?.parameters {
        let bindingNames = (0..<parameters.count).map { "v\($0)" }.joined(separator: ", ")
        let returnNames = parameters.enumerated()
          .map { "\($1.firstName.map { "\($0.text): " } ?? "")v\($0)" }
          .joined(separator: ", ")
        return """
          case let .\(name)(\(bindingNames)):
          return .\(name)(\(returnNames))
          """
      } else {
        return """
          case .\(name):
          return .\(name)
          """
      }
    case .ifConfig(let configs):
      return Self.renderedIfConfig(configs) { $0.storeScope } ?? ""
    }
  }
}

extension [ReducerCase] {
  init(members: MemberBlockItemListSyntax) {
    self = members.flatMap {
      if let enumCaseDecl = $0.decl.as(EnumCaseDeclSyntax.self) {
        return enumCaseDecl.elements.map {
          ReducerCase.element($0, attribute: enumCaseDecl.attribute)
        }
      }
      if let ifConfigDecl = $0.decl.as(IfConfigDeclSyntax.self) {
        let configs = ifConfigDecl.clauses.flatMap { decl -> [ReducerCase.IfConfig] in
          guard let elements = decl.elements?.as(MemberBlockItemListSyntax.self)
          else { return [] }
          return [
            ReducerCase.IfConfig(
              poundKeyword: decl.poundKeyword,
              condition: decl.condition,
              cases: Array(members: elements)
            )
          ]
        }
        return [.ifConfig(configs)]
      }
      return []
    }
  }

  // NB: An action is only visible to a case in the same '#if' clause, or in a clause nested in it.
  fileprivate func resolvingExplicitActions(
    _ actionCases: [ReducerCase],
    outer: [String: EnumCaseElementSyntax] = [:]
  ) -> [ReducerCase] {
    var visible = outer
    for case .element(let element, _, _) in actionCases {
      visible[element.name.text] = element
    }
    return self.map { reducerCase in
      switch reducerCase {
      case .element(let element, .ignored, _):
        guard
          let actionParameters = visible[element.name.text]?.parameterClause?.parameters,
          actionParameters.count == 1,
          let actionType = actionParameters.first?.type,
          element.parameterClause?.parameters.count == 1
        else { return reducerCase }
        return .element(element, attribute: .ignored, explicitActionType: actionType)
      case .element:
        return reducerCase
      case .ifConfig(let configs):
        return .ifConfig(
          configs.indices.map { index in
            let conditions = configs[...index].map { $0.condition?.trimmedDescription }
            let matchingActionCases = actionCases.flatMap { actionCase -> [ReducerCase] in
              guard
                case .ifConfig(let actionConfigs) = actionCase,
                actionConfigs.indices.contains(index),
                actionConfigs[...index].map({ $0.condition?.trimmedDescription }) == conditions
              else { return [] }
              return actionConfigs[index].cases
            }
            return ReducerCase.IfConfig(
              poundKeyword: configs[index].poundKeyword,
              condition: configs[index].condition,
              cases: configs[index].cases
                .resolvingExplicitActions(matchingActionCases, outer: visible)
            )
          }
        )
      }
    }
  }
}

extension [String] {
  var withCasePathsQualified: Self {
    self.flatMap { [$0, "CasePaths.\($0)"] }
  }

  var withQualified: Self {
    self.flatMap { [$0, "ComposableArchitecture.\($0)"] }
  }
}

struct MacroExpansionNoteMessage: NoteMessage {
  var message: String

  init(_ message: String) {
    self.message = message
  }

  var fixItID: MessageID {
    self.noteID
  }

  var noteID: MessageID {
    MessageID(domain: diagnosticDomain, id: "\(Self.self)")
  }
}

private let diagnosticDomain: String = "ComposableArchitectureMacros"

extension EnumCaseDeclSyntax {
  fileprivate var attribute: ReducerCase.Attribute? {
    if self.isIgnored {
      return .ignored
    } else if self.isEphemeral {
      return .ephemeral
    } else {
      return nil
    }
  }

  fileprivate var isIgnored: Bool {
    self.attributes.contains("ReducerCaseIgnored")
      || self.elements.contains { $0.parameterClause?.parameters.count != 1 }
  }

  fileprivate var isEphemeral: Bool {
    self.attributes.contains("ReducerCaseEphemeral")
      || self.elements.contains {
        guard
          let parameterClause = $0.parameterClause,
          parameterClause.parameters.count == 1,
          let parameter = parameterClause.parameters.first,
          parameter.type.as(IdentifierTypeSyntax.self)?.isEphemeral == true
        else { return false }
        return true
      }
  }
}

extension EnumCaseElementSyntax {
  fileprivate var type: Self {
    var element = self
    if var parameterClause = element.parameterClause {
      parameterClause.parameters[parameterClause.parameters.startIndex].defaultValue = nil
      element.parameterClause = parameterClause
    }
    return element
  }

  fileprivate func suffixed(_ suffix: TokenSyntax) -> Self {
    var element = self
    if var parameterClause = element.parameterClause,
      let type = parameterClause.parameters.first?.type
    {
      let type = MemberTypeSyntax(baseType: type.trimmed, name: suffix)
      parameterClause.parameters[parameterClause.parameters.startIndex].type = TypeSyntax(type)
      element.parameterClause = parameterClause
    }
    return element
  }
}

extension AttributeListSyntax {
  fileprivate func contains(_ name: TokenSyntax) -> Bool {
    self.contains {
      guard
        case .attribute(let attribute) = $0,
        attribute.attributeName.as(IdentifierTypeSyntax.self)?.name.text == name.text
      else { return false }
      return true
    }
  }
}

enum ReducerCaseEphemeralMacro: PeerMacro {
  static func expansion(
    of node: AttributeSyntax,
    providingPeersOf declaration: some DeclSyntaxProtocol,
    in context: some MacroExpansionContext
  ) throws -> [DeclSyntax] {
    []
  }
}

enum ReducerCaseIgnoredMacro: PeerMacro {
  static func expansion(
    of node: AttributeSyntax,
    providingPeersOf declaration: some DeclSyntaxProtocol,
    in context: some MacroExpansionContext
  ) throws -> [DeclSyntax] {
    []
  }
}
