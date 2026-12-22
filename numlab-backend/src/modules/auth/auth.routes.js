'use strict';

const express = require('express');
const authController = require('./auth.controller');
const authenticate = require('../../common/middleware/authenticate');
const { limitIp, limitUser, withConcurrency } = require('../../common/middleware/rateLimiter');

const router = express.Router();

router.post('/register', limitIp('registerIp'), withConcurrency('passwordWork', authController.register));
router.post('/login', limitIp('loginIp'), withConcurrency('passwordWork', authController.login));
router.post('/refresh', limitIp('refreshIp'), withConcurrency('sessionWork', authController.refresh));
router.post('/logout', limitIp('logoutIp'), withConcurrency('sessionWork', authController.logout));
router.post('/logout-all', limitIp('logoutIp'), authenticate, limitUser('logoutAllUser'),
  withConcurrency('sessionWork', authController.logoutAll));

module.exports = router;
