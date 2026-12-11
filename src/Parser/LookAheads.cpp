#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Types/Types.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Target/LibraryPaths.h>

#include <cstdio>
#include <cstdlib>

namespace Omniscript {

extern std::shared_ptr<FunctionType> g_lambdaExprHint;   // defined in ParseFunctions.cpp
extern bool g_lambdaExprForm;

// Add these functions to your LookAheads.cpp file
bool Parser::checkIfLambdaExpression() {
    int i = 0;
    bool parenForm = false;

    // Optional name (for `fn foo(...)` form, currentToken is 'fn')
    if (currentToken.getType() == TokenTypes::Function) {
        i++;
        if (lexer.peekToken(i).getType() != TokenTypes::Identifier) return false;
        i++;
    } else if (currentToken.getType() == TokenTypes::Identifier) {
        i++;
    } else if (currentToken.getType() == TokenTypes::LeftParen) {
        // Short lambda `(x: int) => int { ... }`: no `fn`, no name. Only the typed-parameter shape counts, so a
        // parenthesised expression and a match pattern `(a) => value` are never taken for one.
        if (inMatchPattern_) return false;
        const TokenTypes first = lexer.peekToken(1).getType();
        const bool emptyOrTyped = first == TokenTypes::RightParen ||
            (first == TokenTypes::Identifier && lexer.peekToken(2).getType() == TokenTypes::Colon);
        if (!emptyOrTyped) return false;
        parenForm = true;
    } else {
        return false;
    }

    // Must have '('. In the short form '(' is the current token (peekToken(0) is not it), so scanning starts at 1.
    if (!parenForm && lexer.peekToken(i).getType() != TokenTypes::LeftParen) return false;

    // Find matching ')' — this walks through any nested parens (e.g. `fn(int) => int` as a param type)
    int parenDepth = 1;
    i++;
    while (parenDepth > 0 && lexer.peekToken(i).getType() != TokenTypes::EOI) {
        TokenTypes t = lexer.peekToken(i).getType();
        if (t == TokenTypes::LeftParen)  parenDepth++;
        if (t == TokenTypes::RightParen) parenDepth--;
        i++;
    }
    if (parenDepth != 0) return false;

    // Must have '=>' — handle both single-token Arrow and two-token Assign + GreaterThan
    if (lexer.peekToken(i).getType() == TokenTypes::Arrow) {
        i++;
    } else if (lexer.peekToken(i).getType() == TokenTypes::Assign &&
               lexer.peekToken(i + 1).getType() == TokenTypes::GreaterThan) {
        i += 2;
    } else {
        return false;
    }

    // Short form: the tokens between '=>' and '{' must all be part of a return type. Anything else (an operator,
    // a literal expression, a ')' that closes an enclosing call, ';') means there is no block body.
    if (parenForm) {
      auto scanBlock = [&]() -> bool {
        int angle = 0, paren = 0, bracket = 0;
        for (;; i++) {
            const TokenTypes t = lexer.peekToken(i).getType();
            switch (t) {
                case TokenTypes::Identifier: case TokenTypes::Dot: case TokenTypes::Multiply:
                case TokenTypes::BitwiseAnd: case TokenTypes::QuestionMark: case TokenTypes::IntegerLiteral:
                case TokenTypes::Function: case TokenTypes::Arrow: case TokenTypes::Colon:
                    continue;
                case TokenTypes::Newline: continue;
                case TokenTypes::LessThan: angle++; continue;
                case TokenTypes::GreaterThan: if (angle == 0) return false; angle--; continue;
                case TokenTypes::ShiftRight: if (angle < 2) return false; angle -= 2; continue;
                case TokenTypes::LeftBracket: bracket++; continue;
                case TokenTypes::RightBracket: if (bracket == 0) return false; bracket--; continue;
                case TokenTypes::LeftParen: paren++; continue;
                case TokenTypes::RightParen: if (paren == 0) return false; paren--; continue;
                case TokenTypes::Comma: if (angle == 0 && paren == 0) return false; continue;
                case TokenTypes::LeftBrace: return angle == 0 && paren == 0 && bracket == 0;
                default: return false;
            }
        }
      };
      const bool block = scanBlock();
      g_lambdaExprForm = false;
      if (block) return true;
      // No block body. With a declared function type as the target, `(x: int) => x + 1` is an expression lambda.
      if (g_lambdaExprHint) { g_lambdaExprForm = true; return true; }
      return false;
    }

    // After '=>', scan for '{'. Track nesting of () and [] so that return types like
    // `fn(int) => void` or `[4]float` don't confuse the scan. If we hit ';' or '}' first,
    // it's a declaration (extern) with no body → not a lambda.
    int bracketDepth = 0;
    int parenDepth2 = 0;
    while (lexer.peekToken(i).getType() != TokenTypes::EOI) {
        TokenTypes t = lexer.peekToken(i).getType();

        if      (t == TokenTypes::LeftBracket)  bracketDepth++;
        else if (t == TokenTypes::RightBracket) bracketDepth--;
        else if (t == TokenTypes::LeftParen)    parenDepth2++;
        else if (t == TokenTypes::RightParen)   parenDepth2--;
        else if (t == TokenTypes::LeftBrace && bracketDepth == 0 && parenDepth2 == 0) {
            return true;   // found body — it's a lambda
        }
        else if (t == TokenTypes::Semicolon && bracketDepth == 0 && parenDepth2 == 0) {
            return false;  // no body — extern/declaration
        }
        else if (t == TokenTypes::RightBrace) {
            return false;  // unexpected close
        }

        i++;
    }

    return false;
}

int Parser::parseParameterListLookahead(int startIndex) {
    int i = startIndex;
    
    // Handle empty parameter list
    if (lexer.peekToken(i).getType() == TokenTypes::RightParen) {
        i++; // consume ')'
        return i;
    }
    
    while (lexer.peekToken(i).getType() != TokenTypes::RightParen) {
        // Must have parameter name
        if (lexer.peekToken(i).getType() != TokenTypes::Identifier) {
            return -1; // Invalid parameter
        }
        i++; // consume parameter name
        
        // Optional type annotation
        if (lexer.peekToken(i).getType() == TokenTypes::Colon) {
            i++; // consume ':'
            
            // Skip over type (simplified lookahead)
            int typeEndIndex = parseTypeLookahead(i);
            if (typeEndIndex == -1) {
                return -1;
            }
            i = typeEndIndex;
        }
        
        // Optional default value
        if (lexer.peekToken(i).getType() == TokenTypes::Assign) {
            i++; // consume '='
            // Skip over default value (simplified)
            if (lexer.peekToken(i).getType() == TokenTypes::IntegerLiteral ||
                lexer.peekToken(i).getType() == TokenTypes::FloatLiteral ||
                lexer.peekToken(i).getType() == TokenTypes::StringLiteral ||
                lexer.peekToken(i).getType() == TokenTypes::Identifier) {
                i++;
            } else {
                return -1; // Invalid default value
            }
        }
        
        // Handle parameter separator
        if (lexer.peekToken(i).getType() == TokenTypes::Comma) {
            i++; // consume ','
        } else if (lexer.peekToken(i).getType() != TokenTypes::RightParen) {
            return -1; // Expected comma or closing paren
        }
    }
    
    if (lexer.peekToken(i).getType() == TokenTypes::RightParen) {
        i++; // consume ')'
        return i;
    }
    
    return -1;
}

int Parser::parseOptionalReturnTypeLookahead(int startIndex) {
    int i = startIndex;
    
    if (lexer.peekToken(i).getType() == TokenTypes::Colon) {
        i++; // consume ':'
        
        // Parse return type (simplified lookahead)
        int typeEndIndex = parseTypeLookahead(i);
        if (typeEndIndex == -1) {
            return -1;
        }
        i = typeEndIndex;
    }
    
    return i;
}

int Parser::parseTypeLookahead(int startIndex) {
    int i = startIndex;
    
    // Handle function types (`fn(...) => R` and the soft keyword `closure(...) => R`)
    if (lexer.peekToken(i).getType() == TokenTypes::Function ||
        (lexer.peekToken(i).getType() == TokenTypes::Identifier &&
         lexer.peekToken(i).getValue() == "closure" &&
         lexer.peekToken(i + 1).getType() == TokenTypes::LeftParen)) {
        i++; // consume 'fn' / 'closure'
        
        // Skip function signature for lookahead
        if (lexer.peekToken(i).getType() == TokenTypes::LeftParen) {
            int parenCount = 1;
            i++; // consume '('
            
            while (parenCount > 0 && lexer.peekToken(i).getType() != TokenTypes::EOI) {
                if (lexer.peekToken(i).getType() == TokenTypes::LeftParen) {
                    parenCount++;
                } else if (lexer.peekToken(i).getType() == TokenTypes::RightParen) {
                    parenCount--;
                }
                i++;
            }
            
            // Skip arrow and return type
            if (lexer.peekToken(i).getType() == TokenTypes::Arrow) {
                i++; // consume '=>'
                return parseTypeLookahead(i); // Parse return type recursively
            }
        }
        
        return i;
    }
    
    // Handle type modifiers (*, &, ?)
    while (lexer.peekToken(i).getType() == TokenTypes::Multiply ||
           lexer.peekToken(i).getType() == TokenTypes::BitwiseAnd ||
           lexer.peekToken(i).getType() == TokenTypes::QuestionMark) {
        i++;
    }
    
    // Must have base type
    if (lexer.peekToken(i).getType() != TokenTypes::Identifier) {
        return -1;
    }
    i++; // consume base type
    
    // Handle dotted types (e.g., std.vector)
    while (lexer.peekToken(i).getType() == TokenTypes::Dot) {
        i++; // consume '.'
        if (lexer.peekToken(i).getType() != TokenTypes::Identifier) {
            return -1;
        }
        i++; // consume identifier
    }
    
    // Handle trailing modifiers
    while (lexer.peekToken(i).getType() == TokenTypes::Multiply ||
           lexer.peekToken(i).getType() == TokenTypes::BitwiseAnd ||
           lexer.peekToken(i).getType() == TokenTypes::QuestionMark) {
        i++;
    }
    
    // Handle array types
    while (lexer.peekToken(i).getType() == TokenTypes::LeftBracket) {
        i++; // consume '['
        
        // Skip array size
        if (lexer.peekToken(i).getType() == TokenTypes::IntegerLiteral ||
            lexer.peekToken(i).getType() == TokenTypes::Identifier) {
            i++;
        } else {
            return -1; // Invalid array size
        }
        
        if (lexer.peekToken(i).getType() != TokenTypes::RightBracket) {
            return -1; // Missing closing bracket
        }
        i++; // consume ']'
    }
    
    return i;
}

}