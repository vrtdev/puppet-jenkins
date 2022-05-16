# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'jenkins class' do
  context 'default parameters' do
    include_examples 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          class {'jenkins':
            cli => true,
          }
        PUPPET
      end
    end

    describe port(8080) do
      it {
        sleep(10) # Jenkins takes a while to start up
        is_expected.to be_listening
      }
    end

    describe file('/usr/share/java/jenkins-cli.jar') do
      it { is_expected.to be_file }
      it { is_expected.to be_readable.by('owner') }
      it { is_expected.to be_writable.by('owner') }
      it { is_expected.to be_readable.by('group') }
      it { is_expected.to be_readable.by('others') }
    end

    describe file('/etc/systemd/system/jenkins.service.d/puppet-overrides.conf') do
      it { is_expected.to be_file }
      it { is_expected.to contain 'Environment=' }
    end

    describe service('jenkins') do
      it { is_expected.to be_running }
      it { is_expected.to be_enabled }
    end

    describe process('java') do
      it { is_expected.to be_running }
      its(:args) { is_expected.to match(%r{-Djenkins\.install\.runSetupWizard=false}) }
    end
  end

  context 'executors' do
    include_examples 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          class {'jenkins':
            executors => 42,
          }
        PUPPET
      end
    end

    describe port(8080) do
      # jenkins should already have been running so we shouldn't have to
      # sleep
      it { is_expected.to be_listening }
    end

    describe service('jenkins') do
      it { is_expected.to be_running }
      it { is_expected.to be_enabled }
    end

    describe file('/var/lib/jenkins/config.xml') do
      it { is_expected.to contain '  <numExecutors>42</numExecutors>' }
    end
  end

  context 'slaveagentport' do
    it 'should work with no errors' do
      pp = <<-EOS
      class {'jenkins':
        slaveagentport => 7777,
      }
    EOS

      apply2(pp)
    end

    describe port(8080) do
      # jenkins should already have been running so we shouldn't have to
      # sleep
      it { should be_listening }
    end

    describe service('jenkins') do
      it { should be_running }
      it { should be_enabled }
    end

    describe file('/var/lib/jenkins/config.xml') do
      it { should contain '  <slaveAgentPort>7777</slaveAgentPort>' }
    end
  end # slaveagentport

  context 'security mode with username / password cli auth' do
    it 'should work with no errors' do
      pp = <<-EOS
      class {'jenkins':
        cli_remoting_free  => true,
        cli                => true,
        cli_username       => 'puppet',
        cli_password       => 'test123',
        bootstrapuser_hash => {
          'puppet' => {
            ensure    => present,
            email     => 'user@host.com',
            password  => 'test123',
            full_name => 'Puppet bootstrapping user, do not remove',
          }
        },
      }
      class { 'jenkins::security':
        security_model => full_control,
      }
      EOS

      apply2(pp)

      pp = <<-EOS
      class {'jenkins':
        cli_remoting_free  => true,
        cli                => true,
        cli_username       => 'puppet',
        cli_password       => 'test123',
      }
      class { 'jenkins::security':
        security_model => unsecured,
      }
      EOS
      apply2(pp)
      
    end
  end # security mode with username / password

end
