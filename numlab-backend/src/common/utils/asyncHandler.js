'use strict';

module.exports = function asyncHandler(fn) {
  return function wrappedAsyncHandler(req, res, next) {
    const work = Promise.resolve(fn(req, res, next)).catch(next);
    req.app?.locals.trackWork?.(work);
    return work;
  };
};
