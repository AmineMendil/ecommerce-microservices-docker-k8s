package com.tpmigration.commandeservice.repository;

import com.tpmigration.commandeservice.domain.Commande;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
@Repository
public interface CommandeRepository extends JpaRepository<Commande, Long> {
}
