// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.28;

/// @notice Clave de negocio que identifica al facet BovineAcquisition en el resolver del diamante.
bytes32 constant _BOVINE_AQUISITION_RESOLVER_KEY = keccak256("BOVINE_ACQUISITION");

/// @notice Rol de administración general del módulo (setRega, setAgeLimits).
bytes32 constant _BOVINE_AQUISITION_ROLE = keccak256("BOVINE_AQUISITION_ROLE");

/// @notice Rol de operador (proponer y aprobar adquisiciones, actualizar explotaciones, retirar animales).
bytes32 constant _BOVINE_AQUISITION_OPERATOR_ROLE = keccak256("BOVINE_AQUISITION_OPERATOR_ROLE");

/// @notice Rol de registrador (registrar nuevos animales en el sistema).
bytes32 constant _BOVINE_AQUISITION_REGISTER_ROLE = keccak256("BOVINE_AQUISITION_REGISTER_ROLE");

/// @notice Posición de storage del módulo BovineAcquisition en el diamante.
/// @dev Se calcula como keccak256(abi.encodePacked("BovineAcquisition.storage")) para evitar
///      colisiones con otros facets del diamante.
bytes32 constant _BOVINE_AQUISITION_STORAGE_POSITION = keccak256(abi.encodePacked("BovineAcquisition.storage"));
