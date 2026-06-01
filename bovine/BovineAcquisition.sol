// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.28;

import {IBovineAcquisition} from './IBovineAcquisition.sol';
import {BovineAcquisitionInternal} from './BovineAcquisitionInternal.sol';
import {
    _BOVINE_AQUISITION_ROLE,
    _BOVINE_AQUISITION_OPERATOR_ROLE,
    _BOVINE_AQUISITION_REGISTER_ROLE
} from '../commons/commons.sol';

/// @title BovineAcquisition
/// @notice Capa externa del módulo de adquisición de bovinos.
/// @dev Expone las funciones públicas del módulo aplicando los controles de acceso
///      (RBAC del diamante) y el modificador `whenNotPaused` heredado de la cadena
///      ISBE (Common → PauseInternalCommon). Toda la lógica de negocio reside en
///      `BovineAcquisitionInternal`; esta capa solo orquesta los modificadores y
///      delega en las funciones internas.
abstract contract BovineAcquisition is IBovineAcquisition, BovineAcquisitionInternal {
    // ============================================================
    // FUNCIONES DE CONFIGURACIÓN
    // ============================================================

    /// @inheritdoc IBovineAcquisition
    function setRega(bytes32 rega, bool enabled)
        external
        onlyRole(_BOVINE_AQUISITION_ROLE)
        whenNotPaused
    {
        _setRega(rega, enabled);
    }

    /// @inheritdoc IBovineAcquisition
    function setAgeLimits(uint16 _minAgeDays, uint16 _maxAgeDays)
        external
        onlyRole(_BOVINE_AQUISITION_ROLE)
        whenNotPaused
    {
        _setAgeLimits(_minAgeDays, _maxAgeDays);
    }

    // ============================================================
    // FUNCIONES DE REGISTRO
    // ============================================================

    /// @inheritdoc IBovineAcquisition
    function registerAnimal(
        bytes32 id,
        uint64 birthDate,
        bytes32 originHoldingId,
        bytes32 motherId,
        bytes32 breed,
        address initialHolder
    )
        external
        onlyRole(_BOVINE_AQUISITION_REGISTER_ROLE)
        whenNotPaused
    {
        _registerAnimal(id, birthDate, originHoldingId, motherId, breed, initialHolder);
    }

    // ============================================================
    // FUNCIONES DE ADQUISICIÓN
    // ============================================================

    /// @inheritdoc IBovineAcquisition
    function proposeAcquisition(bytes32 id, bytes32 destinationHoldingId)
        external
        onlyRole(_BOVINE_AQUISITION_OPERATOR_ROLE)
        whenNotPaused
    {
        _proposeAcquisition(id, destinationHoldingId);
    }

    /// @inheritdoc IBovineAcquisition
    function approveAcquisition(bytes32 id)
        external
        onlyRole(_BOVINE_AQUISITION_OPERATOR_ROLE)
        whenNotPaused
    {
        _approveAcquisition(id);
    }

    // ============================================================
    // FUNCIONES DE OPERACIÓN
    // ============================================================

    /// @inheritdoc IBovineAcquisition
    function updateHolding(bytes32 id, bytes32 newHoldingId)
        external
        onlyRole(_BOVINE_AQUISITION_OPERATOR_ROLE)
        whenNotPaused
    {
        _updateHolding(id, newHoldingId);
    }

    /// @inheritdoc IBovineAcquisition
    function retireAnimal(bytes32 id)
        external
        onlyRole(_BOVINE_AQUISITION_OPERATOR_ROLE)
        whenNotPaused
    {
        _retireAnimal(id);
    }

    // ============================================================
    // FUNCIONES DE LECTURA
    // ============================================================

    /// @inheritdoc IBovineAcquisition
    function getAnimal(bytes32 id) external view returns (Animal memory) {
        return _getAnimal(id);
    }

    /// @inheritdoc IBovineAcquisition
    function animalExists(bytes32 id) external view returns (bool) {
        return _animalExists(id);
    }

    /// @inheritdoc IBovineAcquisition
    function getPendingAcquisition(bytes32 id) external view returns (Acquisition memory) {
        return _getPendingAcquisition(id);
    }

    /// @inheritdoc IBovineAcquisition
    function isRegaAllowed(bytes32 rega) external view returns (bool) {
        return _isRegaAllowed(rega);
    }

    /// @inheritdoc IBovineAcquisition
    function getAgeLimits() external view returns (uint16, uint16) {
        return _getAgeLimits();
    }

    /// @inheritdoc IBovineAcquisition
    function getStatistics() external view returns (uint256 totalRegistered, uint256 totalApproved) {
        return _getStatistics();
    }
}
