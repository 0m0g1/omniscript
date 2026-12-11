#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>

#include <omniscript/Statements/ControlFlowStatements.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Safety/SafeRanges.h>

namespace Omniscript { void flushBoundsGroups(size_t block); }   // IndexAccessStatment.cpp

#include <omniscript/Expressions/BlockExpression.h>

// #include <omniscript/runtime/object.h>
// #include <omniscript/runtime/Class.h>
// #include <omniscript/runtime/Namespace.h>
// #include <omniscript/runtime/Enum.h>
// #include <omniscript/runtime/object.h>
// // #include <omniscript/runtime/Function.h>
// #include <omniscript/runtime/Number.h>
// #include <omniscript/runtime/String.h>
// #include <omniscript/runtime/Pointer.h>

namespace Omniscript {
    
void Initializer::initialize() {
    
    
}

std::shared_ptr<Expression> Initializer::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    return nullptr;
}  


std::shared_ptr<Expression> BlockStatement::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    auto block = std::make_shared<BlockExpression>(expressAsVector(scope));
    block->isGlobal = isGlobal;
    block->setSpan(this->getSpan());
    return block;
}

std::vector<std::shared_ptr<Expression>> BlockStatement::expressAsVector(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    recursiveInternalUpdate();
    
    std::vector<std::shared_ptr<Expression>> results = {};

    // --safety-check: `if (i >= n) { return; }` bounds `i` for the rest of this block (SafeRanges.h).
    const bool lint = SafeRegions::checkEverything();
    SafeRanges::BlockFacts blockFacts(lint);
    auto exitsEarly = [](const std::shared_ptr<Statement>& s) {
        auto ifs = std::dynamic_pointer_cast<IfStatement>(s);
        if (!ifs || ifs->conditions.size() != 1 || ifs->elseBody || ifs->bodies.size() != 1 || !ifs->bodies[0]) return false;
        const auto& body = ifs->bodies[0]->statements;
        if (body.empty() || !body.back()) return false;
        return std::dynamic_pointer_cast<ReturnStatement>(body.back()) != nullptr ||
               std::dynamic_pointer_cast<BreakStatement>(body.back()) != nullptr ||
               std::dynamic_pointer_cast<ContinueStatement>(body.back()) != nullptr;
    };
    
    // // Generate code for each statement in order
    for (size_t idx = 0; idx < statements.size(); ++idx) {
        const auto& stmt = statements[idx];
        if (!stmt) {
            console.reportWarning(
                Console::formatString(
                    "Null statement at index %zu / %zu in block",
                    idx, statements.size()),
                getSpan());
            continue;
        }
        DEBUG_LOG(stmt->toString());
        
        if (auto typed = std::dynamic_pointer_cast<ScopedStatement>(stmt)) {
            if (type) {
                typed->setType(type);
            }
        }

        if (auto typed = std::dynamic_pointer_cast<ReturnStatement>(stmt)) {
            if (type) {
                typed->setType(type);
            }
        } else if (auto assignment = std::dynamic_pointer_cast<Assignment>(stmt)) {
            assignment->setGlobalVisibilityTo(false);
        }

        // Never push null expressions: a failed statement would otherwise become a
        // null entry in the block and produce a malformed LLVM basic block downstream.
        auto expr = stmt->express(scope);
        if (!expr) {
            DEBUG_LOG("[BlockStatement] Statement failed to express, skipping: " + stmt->toString());
            continue;
        }
        results.push_back(expr);
        if (lint && exitsEarly(stmt))
            SafeRanges::assumeFalse(std::dynamic_pointer_cast<IfStatement>(stmt)->conditions[0]);
        
        // // If the current block already has a terminator, stop generating
        // if (generator.currentBlockHasTerminator()) {
        //     break;
        // }
    }
    
    if (lint) flushBoundsGroups(SafeRanges::currentBlock());   // grouped bounds warnings for this block

    // // Pop the scope we created for this block
    // generator.popScope();
    
    // // Return the last computed value (may be nullptr for statements without values)
    // return lastValue;
    return results;
}

bool BlockStatement::hasSideEffects() {
    return !isCompileTimeEvaluatable();
}


bool BlockStatement::isCompileTimeEvaluatable() {
    for (const auto& stmt : statements) {
        if (!stmt->isCompileTimeEvaluatable()) {
            return false;
        }
    }
    return true;
}

void BlockStatement::recursiveInternalUpdate() {
    resolveGenerics();
    
    updateInternalContext();

    for (auto& stmt : statements) {
        if (auto assign = std::dynamic_pointer_cast<Assignment>(stmt)) {
            if (assign->isStatic) {
                assign->isGlobal = true;
            } else {
                assign->isGlobal = isGlobal;
            }
        }
        // Todo: work on for loop bodies, while loop etc
        if (auto innerBlock = std::dynamic_pointer_cast<BlockStatement>(stmt)) {
            innerBlock->isGlobal = isGlobal;
        }
    }
}

void BlockStatement::updateInternalContext() {
    for (auto& stmt : statements) {
        if (auto ctxAware = std::dynamic_pointer_cast<ContextAwareStatement>(stmt)) {
            extendContextOf(ctxAware);
        }
        // Todo: work on for loop bodies, while loop etc
        // Todo: Also in internal assignments that are not in bodies?
        // if (auto innerBlock = std::dynamic_pointer_cast<BlockStatement>(stmt)) {
        //     innerBlock->markAsInternal();
        // }
    }
}

} // namespace Omniscript