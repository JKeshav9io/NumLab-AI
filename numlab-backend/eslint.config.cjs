'use strict';

module.exports = [
  { ignores: ['src/generated/**'] },
  {
    files: ['**/*.{js,cjs}'],
    languageOptions: { ecmaVersion: 2024, sourceType: 'commonjs' },
    rules: {
      'no-constant-binary-expression': 'error',
      'no-debugger': 'error',
      'no-dupe-args': 'error',
      'no-dupe-keys': 'error',
      'no-irregular-whitespace': 'error',
      'no-redeclare': 'error',
      'no-sparse-arrays': 'error',
      'no-unreachable': 'error',
      'no-unsafe-negation': 'error',
      'valid-typeof': 'error',
    },
  },
];
