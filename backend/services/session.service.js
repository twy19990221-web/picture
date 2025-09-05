import sessionStore from './session-store.js';

export const getSession = (sessionId) => {
  return sessionStore.getSession(sessionId);
};

export const updateSession = (sessionId, data) => {
  return sessionStore.updateSession(sessionId, data);
};

export const createSession = (sessionId) => {
  return sessionStore.createSession(sessionId);
};

export const deleteSession = (sessionId) => {
  return sessionStore.deleteSession(sessionId);
};